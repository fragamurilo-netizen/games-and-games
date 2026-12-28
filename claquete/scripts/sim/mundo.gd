class_name Mundo
extends RefCounted
## Estado vivo da partida e o relógio semanal. Não conhece tela nenhuma: a interface lê e chama métodos.
## Dinheiro em milhões de dólares. O estado inteiro cabe em _campos() e vai para o arquivo salvo.

const VERSAO := 1
const ANO_ZERO := 2026  # o primeiro ano roda sozinho, para o mercado já ter filmes e recordes no começo
const PASTA := "user://partidas"

var rng := RandomNumberGenerator.new()
var semana := 0
var contador := 0
var estudio := {}
var rivais := {}
var vivos := {}
var novatos := {}
var filmes := {}
var roteiros := []
var titulos := {}
var demanda := {}
var franquias := {}
var negociacoes := {}
var pendencias := []
var noticias := []
var recebiveis := []
var historico := []
var indicados := {}
var premiacoes := []
var conquistas := {}
var fim := ""
var campeao_semana := []


func _campos() -> Array:
	return ["semana", "contador", "estudio", "rivais", "vivos", "novatos", "filmes", "roteiros", "titulos", "demanda", "franquias",
		"negociacoes", "pendencias", "noticias", "recebiveis", "historico", "indicados", "premiacoes", "conquistas", "fim", "campeao_semana"]


# ---------- início, salvar e carregar

static func novo(nome: String, inicio: String, semente := 0) -> Mundo:
	Banco.carregar()
	var m := Mundo.new()
	m.rng.seed = semente if semente else int(Time.get_unix_time_from_system() * 1000.0)
	var ini: Dictionary = Banco.mercado.inicios[inicio]
	m.estudio = {"nome": nome, "inicio": inicio, "caixa": float(ini.caixa), "prestigio": float(ini.prestigio), "divida": 0.0, "negativo": 0,
		"deps": {}, "faturou": 0.0, "gastou": 0.0}
	for d in Banco.mercado.departamentos:
		m.estudio.deps[d] = int(ini.deps)
	for g in Banco.generos:
		m.demanda[g] = m.rng.randf_range(0.88, 1.12)
	for id in Banco.gente:
		m.vivos[id] = m._vivo(float(Banco.gente[id].fama))
	for r in Banco.mercado.rivais:
		m.rivais[r.id] = {"id": r.id, "nome": r.nome, "caixa": float(r.caixa), "prestigio": float(r.prestigio), "foco": r.foco, "ritmo": r.ritmo, "receita_ano": 0.0}
	for i in 44:
		m._novo_filme_rival(m.sortear(m.rivais.keys()), true)
	for i in 52:
		m._semana_do_mundo()
	m.noticias.clear()
	m._renovar_roteiros(9)
	m.noticia("estudio", "%s abre as portas em %s." % [nome, m.data_txt()])
	return m


## Estúdio de mentira para o fundo do menu inicial.
static func vitrine() -> Mundo:
	var m := Mundo.new()
	m.estudio = {"nome": "Claquete", "caixa": 1.0, "prestigio": 80.0}
	return m


func _vivo(fama: float) -> Dictionary:
	return {"fama": fama, "relacao": 0.0, "ocupado": 0, "aposentado": false, "filmes": [], "premios": 0, "var": 0.0}


func salvar(vaga := "auto") -> Error:
	DirAccess.make_dir_recursive_absolute(PASTA)
	var d := {"versao": VERSAO, "rng_seed": rng.seed, "rng_state": rng.state}
	for c in _campos():
		d[c] = get(c)
	# Grava ao lado e só então troca, para uma queda no meio não estragar a partida salva.
	var tmp := "%s/%s.tmp" % [PASTA, vaga]
	var a := FileAccess.open_compressed(tmp, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if a == null:
		return FileAccess.get_open_error()
	a.store_var(d)
	a.close()
	return DirAccess.rename_absolute(tmp, "%s/%s.sav" % [PASTA, vaga])


static func existe(vaga := "auto") -> bool:
	return FileAccess.file_exists("%s/%s.sav" % [PASTA, vaga])


static func abrir(vaga := "auto") -> Mundo:
	Banco.carregar()
	var a := FileAccess.open_compressed("%s/%s.sav" % [PASTA, vaga], FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if a == null:
		return null
	var d = a.get_var()
	if not d is Dictionary or int(d.get("versao", 0)) > VERSAO:
		return null
	var m := Mundo.new()
	for c in m._campos():
		if d.has(c):
			m.set(c, d[c])
	m.rng.seed = d.rng_seed
	m.rng.state = d.rng_state
	# O elenco do jogo cresce entre versões: quem entrou depois aparece nas partidas antigas.
	for id in Banco.gente:
		if not m.vivos.has(id):
			m.vivos[id] = m._vivo(float(Banco.gente[id].fama))
	return m


# ---------- consultas

func pessoa(id: String) -> Dictionary:
	if Banco.gente.has(id):
		return Banco.gente[id]
	if novatos.has(id):
		return novatos[id]
	return {"id": id, "papel": "ator", "nome": "Nome fora do elenco", "nasc": 1980, "pais": "Outro", "sexo": "X", "talento": 50, "fama": 40, "fortes": ["drama"],
		"filmes": [], "oscars": 0, "generos": Banco.gente.values()[0].generos, "atrib": Banco.gente.values()[0].atrib, "bio": "", "bio_url": "", "foto": "", "credito": null}


func ano() -> int:
	return ANO_ZERO + semana / 52


func data_txt(s := -1) -> String:
	if s < 0:
		s = semana
	var meses := ["janeiro", "fevereiro", "março", "abril", "maio", "junho", "julho", "agosto", "setembro", "outubro", "novembro", "dezembro"]
	var dia := (s % 52) * 7
	var mes := mini(11, int(dia / 30.4))
	return "%d de %s de %d" % [mini(28, int(dia - mes * 30.4) + 1), meses[mes], ANO_ZERO + s / 52]


func sortear(lista: Array) -> Variant:
	return lista[rng.randi() % lista.size()]


func novo_id(prefixo: String) -> String:
	contador += 1
	return prefixo + str(contador)


func nivel(dep: String) -> int:
	return int(estudio.deps[dep])


func nivel_de(dono: String, dep: String) -> int:
	return nivel(dep) if dono == "jogador" else 3


func prestigio(dono: String) -> float:
	return estudio.prestigio if dono == "jogador" else rivais[dono].prestigio


func nome_estudio(dono: String) -> String:
	return estudio.nome if dono == "jogador" else rivais[dono].nome


func meus(fase := "") -> Array:
	return filmes.values().filter(func(f): return f.estudio == "jogador" and (fase == "" or f.fase == fase))


func cartaz() -> Array:
	return filmes.values().filter(func(f): return f.fase == "cartaz")


func dinheiro(v: float) -> String:
	var s := "-" if v < 0 else ""
	v = absf(v)
	if v >= 1000.0:
		return s + "US$ " + ("%.2f bi" % (v / 1000.0)).replace(".", ",")
	if v < 0.0005:
		return "US$ 0"
	if v < 1.0:
		return s + "US$ %d mil" % int(round(v * 1000.0))
	return s + "US$ " + ("%.1f mi" % v).replace(".", ",")


func custo_fixo() -> float:
	var t := 0.02
	for d in estudio.deps:
		t += 0.01 * pow(estudio.deps[d], 1.7)
	return t


func limite_credito() -> float:
	return maxf(0.0, 15.0 + estudio.prestigio * 2.2 - estudio.divida)


func lucro(f: Dictionary) -> float:
	return f.receita - f.gasto


# ---------- ações do jogador

func pagar(v: float) -> void:
	estudio.caixa -= v
	estudio.gastou += v


func receber(v: float) -> void:
	estudio.caixa += v
	estudio.faturou += v


func noticia(tipo: String, txt: String, filme := "") -> void:
	noticias.push_front({"s": semana, "tipo": tipo, "txt": txt, "filme": filme})
	if noticias.size() > 160:
		noticias.resize(160)


func mudar_relacao(id: String, v: float) -> void:
	vivos[id].relacao = clampf(vivos[id].relacao + v, -100.0, 100.0)


func comprar_roteiro(id: String) -> Dictionary:
	for r in roteiros:
		if r.id == id and r.preco <= estudio.caixa:
			pagar(r.preco)
			roteiros.erase(r)
			var f := Producao.criar(self, r, "jogador")
			filmes[f.id] = f
			return f
	return {}


func custo_encomenda(nivel_autor: int) -> float:
	return [0.25, 1.0, 3.2][nivel_autor]


## Encomenda: o jogador define gênero, tema e título; o texto fica pronto na hora com qualidade pela equipe.
func encomendar(titulo: String, genero: String, genero2: String, tema: String, nivel_autor: int) -> Dictionary:
	var custo := custo_encomenda(nivel_autor)
	if custo > estudio.caixa:
		return {}
	pagar(custo)
	var base: float = [48.0, 58.0, 68.0][nivel_autor] + nivel("roteiro") * 1.6 + rng.randfn(0, 7)
	var r := Roteiro.criar(self, genero, base, {"titulo": titulo.strip_edges(), "genero2": genero2, "tema": tema})
	r.preco = custo
	var f := Producao.criar(self, r, "jogador")
	f.reescrita_ate = semana + [5, 7, 9][nivel_autor]
	filmes[f.id] = f
	return f


func continuar_franquia(origem: Dictionary) -> Dictionary:
	var custo := 1.5
	if origem.sequencia or custo > estudio.caixa:
		return {}
	pagar(custo)
	origem.sequencia = true
	var nome: String = origem.franquia if origem.franquia != "" else origem.titulo
	if not franquias.has(nome):
		franquias[nome] = {"forca": (origem.publico + clampf(origem.bilheteria / maxf(1.0, origem.gasto) * 20.0, 0, 100)) / 2.0, "partes": 1}
	var fr: Dictionary = franquias[nome]
	fr.partes += 1
	var r := Roteiro.criar(self, origem.genero, 54.0 + nivel("roteiro") * 1.8 + rng.randfn(0, 8),
		{"titulo": "%s: Parte %d" % [nome, fr.partes], "genero2": origem.genero2, "tema": origem.tema, "franquia": nome, "parte": fr.partes})
	r.preco = custo
	r.original = maxf(8.0, origem.original - 18.0)
	# As personagens principais voltam; quem fez o primeiro ganha papel idêntico para ser recontratado.
	for i in mini(2, r.papeis.size()):
		var a: Dictionary = origem.papeis[i].duplicate()
		a.anterior = a.ator
		a.merge({"ator": "", "cache": 0.0, "pct": 0.0, "idade_min": a.idade_min + 2, "idade_max": a.idade_max + 6}, true)
		r.papeis[i] = a
	var f := Producao.criar(self, r, "jogador")
	f.reescrita_ate = semana + 6
	filmes[f.id] = f
	return f


func reescrever(f: Dictionary) -> bool:
	var custo := custo_reescrita(f)
	if f.get("reescritas", 0) >= 3 or custo > estudio.caixa or f.get("reescrita_ate", 0) > semana:
		return false
	pagar(custo)
	f.gasto += custo
	f.reescritas = f.get("reescritas", 0) + 1
	f.q_roteiro = clampf(f.q_roteiro + rng.randf_range(1.0, 8.0 - f.reescritas * 1.5) + nivel("roteiro") * 0.5, 0, 97)
	f.leitura = int(clampf(f.q_roteiro + rng.randfn(0, 7.0 - nivel("roteiro")), 5, 99))
	f.reescrita_ate = semana + 3
	return true


func custo_reescrita(f: Dictionary) -> float:
	return snappedf(0.15 + f.roteiro_preco * 0.3, 0.01)


func propor(f: Dictionary, id: String, indice: int, cache: float, pct: float) -> Dictionary:
	var papel: Dictionary = f.papeis[indice] if indice >= 0 else {}
	var r := Elenco.propor(self, id, f, papel, cache, pct)
	if r.r == "aceito":
		if indice >= 0:
			papel.merge({"ator": id, "cache": cache, "pct": pct}, true)
		else:
			f.merge({"diretor": id, "dir_cache": cache, "dir_pct": pct}, true)
		if vivos[id].fama > 74:
			f.hype += 3.0
			noticia("elenco", "%s entra para %s, de %s." % [pessoa(id).nome, f.titulo, estudio.nome], f.id)
	return r


## Desfazer um contrato antes do sinal verde custa 10% do cachê.
func dispensar(f: Dictionary, indice: int) -> void:
	var id: String = f.papeis[indice].ator if indice >= 0 else f.diretor
	var multa: float = (f.papeis[indice].cache if indice >= 0 else f.dir_cache) * 0.1
	pagar(multa)
	f.gasto += multa
	mudar_relacao(id, -6.0)
	if indice >= 0:
		f.papeis[indice].merge({"ator": "", "cache": 0.0, "pct": 0.0}, true)
	else:
		f.merge({"diretor": "", "dir_cache": 0.0, "dir_pct": 0.0}, true)


func motivo_sem_sinal(f: Dictionary) -> String:
	var falta := Producao.falta(f)
	if f.get("reescrita_ate", 0) > semana:
		return "O roteiro fica pronto em %d semana(s)." % (f.reescrita_ate - semana)
	if not falta.is_empty():
		return "Falta contratar: " + ", ".join(falta) + "."
	for id in f.papeis.map(func(p): return p.ator) + [f.diretor]:
		if vivos[id].aposentado:
			return "%s se aposentou. Dispense e escolha outro nome." % pessoa(id).nome
	for p in f.papeis:
		if not Elenco.livre(self, p.ator):
			return "%s está em outra filmagem até %s." % [pessoa(p.ator).nome, data_txt(vivos[p.ator].ocupado)]
	if not Elenco.livre(self, f.diretor):
		return "%s está em outro filme até %s." % [pessoa(f.diretor).nome, data_txt(vivos[f.diretor].ocupado)]
	return ""


func sinal_verde(f: Dictionary) -> bool:
	if motivo_sem_sinal(f) != "":
		return false
	Producao.sinal_verde(self, f)
	noticia("producao", "%s dá sinal verde para %s, com direção de %s." % [estudio.nome, f.titulo, pessoa(f.diretor).nome], f.id)
	return true


func cancelar(f: Dictionary) -> void:
	for p in f.papeis:
		if p.ator != "" and f.fase in Producao.FASES:
			vivos[p.ator].ocupado = semana
			mudar_relacao(p.ator, -8.0)
	if f.diretor != "" and f.fase in Producao.FASES:
		vivos[f.diretor].ocupado = semana
		mudar_relacao(f.diretor, -8.0)
	if f.fase in Producao.FASES:
		estudio.prestigio = maxf(1.0, estudio.prestigio - 2.0)
		noticia("producao", "%s cancela %s." % [estudio.nome, f.titulo], f.id)
	f.fase = "cancelado"
	pendencias = pendencias.filter(func(p): return p.get("filme", "") != f.id)


func testar_publico(f: Dictionary) -> void:
	pagar(0.15)
	f.gasto += 0.15
	f.testado = true
	f.teste = {"publico": int(clampf(f.publico + rng.randfn(0, 4), 1, 99)), "critica": int(clampf(f.critica + rng.randfn(0, 6), 1, 99))}


func custo_refilmar(f: Dictionary) -> float:
	return snappedf(f.orcamento * 0.08 + 0.1, 0.01)


func refilmar(f: Dictionary) -> void:
	var c := custo_refilmar(f)
	pagar(c)
	f.gasto += c
	var ganho := rng.randf_range(-1.0, 8.0)
	f.qualidade = clampf(f.qualidade + ganho, 1, 98)
	f.publico = clampf(f.publico + ganho, 1, 99)
	f.critica = clampf(f.critica + ganho * 0.8, 1, 99)
	f.refilmou = true
	f.testado = false
	f.data = maxi(int(f.data), semana + 4) if f.data >= 0 else -1
	f.livre_em = semana + 4


func custo_lancamento(plano: Dictionary, estreia: String) -> float:
	var t: float = Banco.mercado.estreias[estreia].custo
	for c in plano:
		t += plano[c]
	return t


func agendar(f: Dictionary, data: int, estreia: String, plano: Dictionary) -> bool:
	var custo := custo_lancamento(plano, estreia)
	if f.fase != "pronto" or f.data >= 0 or custo > estudio.caixa or data <= semana or data < int(f.get("livre_em", 0)):
		return false
	pagar(custo)
	f.gasto += custo
	f.marketing = plano.duplicate()
	f.estreia = estreia
	f.data = data
	noticia("estreia", "%s marca %s para %s." % [estudio.nome, f.titulo, data_txt(data)], f.id)
	return true


func oferta_streaming(f: Dictionary) -> float:
	return snappedf(Producao.custo_total(f) * (0.35 + f.publico / 160.0 + Bilheteria.estrela(self, f) * 0.35), 0.1)


func vender_direto(f: Dictionary) -> void:
	var v := oferta_streaming(f)
	receber(v)
	f.receita += v
	f.streaming = sortear(Banco.mercado.plataformas)
	f.lancado = semana
	f.fase = "catalogo"
	_resenhar(f)
	_repercutir(f, 0.8)
	noticia("streaming", "%s vai direto para a %s." % [f.titulo, f.streaming], f.id)


func melhorar(dep: String) -> bool:
	var c := custo_melhoria(dep)
	if nivel(dep) >= 5 or c > estudio.caixa:
		return false
	pagar(c)
	estudio.deps[dep] += 1
	return true


func custo_melhoria(dep: String) -> float:
	return [0.0, 4.0, 14.0, 38.0, 85.0, 0.0][nivel(dep)]


func emprestar(v: float) -> void:
	v = minf(v, limite_credito())
	estudio.divida += v
	estudio.caixa += v


func quitar(v: float) -> void:
	v = minf(minf(v, estudio.divida), maxf(0.0, estudio.caixa))
	estudio.divida -= v
	estudio.caixa -= v


func decidir(indice: int) -> String:
	var p: Dictionary = pendencias.pop_front()
	var op: Dictionary = p.opcoes[indice]
	match p.tipo:
		"producao":
			pagar(op.custo)
			return Producao.aplicar_evento(self, filmes[p.filme], op)
		"janela":
			return _vender_janela(filmes[p.filme], op)
		"campanha":
			pagar(op.custo)
			indicados.campanha = op.forca
			return op.r
	return ""


# ---------- relógio

## Avança uma semana. Só anda sem decisão pendente.
func avancar() -> bool:
	if not pendencias.is_empty() or fim != "":
		return false
	_semana_do_mundo()
	var fixo := custo_fixo()
	pagar(fixo + estudio.divida * 0.09 / 52.0)
	for r in recebiveis:
		receber(r.valor)
		filmes[r.filme].receita += r.valor
		r.semanas -= 1
	recebiveis = recebiveis.filter(func(r): return r.semanas > 0)
	if semana % 2 == 0:
		_renovar_roteiros(9)
	estudio.negativo = estudio.negativo + 1 if estudio.caixa < 0 else 0
	if estudio.negativo == 1:
		noticia("estudio", "O caixa de %s ficou negativo. O banco dá 16 semanas para resolver." % estudio.nome)
	elif estudio.negativo >= 16:
		fim = "falencia"
	if semana % 4 == 0:
		historico.append({"s": semana, "caixa": estudio.caixa, "prestigio": estudio.prestigio})
	_conferir_conquistas()
	return true


func _semana_do_mundo() -> void:
	semana += 1
	for f in filmes.values():
		match f.fase:
			"pre", "filmagem", "pos":
				var g := Producao.avancar(self, f)
				if f.estudio == "jogador":
					pagar(g)
					if f.fase == "pronto":
						noticia("producao", "%s está pronto para lançar." % f.titulo, f.id)
					else:
						var ev := Producao.sortear_evento(self, f)
						if not ev.is_empty():
							pendencias.append(ev)
				else:
					rivais[f.estudio].caixa -= g
			"pronto":
				if f.estudio != "jogador" and f.data < 0:
					_agendar_rival(f)
				if f.data >= 0 and f.data <= semana:
					_estrear(f)
			"cartaz":
				_semana_cartaz(f)
	var lista := cartaz()
	lista.sort_custom(func(a, b): return a.semanas_bil.back() > b.semanas_bil.back() if a.semanas_bil and b.semanas_bil else a.semanas_bil.size() > b.semanas_bil.size())
	campeao_semana = lista.filter(func(f): return not f.semanas_bil.is_empty()).slice(0, 10).map(func(f): return f.id)
	for id in rivais:
		if rng.randf() < float(rivais[id].ritmo) / 52.0:
			_novo_filme_rival(id)
	for g in demanda:
		demanda[g] = clampf(demanda[g] + rng.randfn(0, 0.012) + (1.0 - demanda[g]) * 0.012, 0.65, 1.4)
	match semana % 52:
		0: _virada_de_ano()
		8: _indicar()
		11: _premiar()


func _estrear(f: Dictionary) -> void:
	Bilheteria.estrear(self, f)
	f.lancado = semana
	_resenhar(f)
	_semana_cartaz(f)


func _semana_cartaz(f: Dictionary) -> void:
	var renda := Bilheteria.semana(self, f)
	var liquido: float = f.parte_semana * (1.0 - Producao.percentual(f) / 100.0)
	f.receita += liquido
	if f.estudio == "jogador":
		receber(liquido)
	else:
		rivais[f.estudio].caixa += liquido
	if f.cartaz_semana == 1:
		var frase := "%s estreia com %s no mundo." % [f.titulo, dinheiro(renda)]
		noticia("estreia", frase, f.id)
	if f.saiu:
		f.fase = "catalogo"
		_repercutir(f, 1.0)
		if f.estudio == "jogador":
			_oferecer_janela(f)
		else:
			var v := valor_janela(f)
			f.receita += v
			rivais[f.estudio].caixa += v


func valor_janela(f: Dictionary) -> float:
	return f.bilheteria * 0.2 + Producao.custo_total(f) * 0.16 * f.publico / 60.0


func _oferecer_janela(f: Dictionary) -> void:
	var v := valor_janela(f)
	var pl: String = sortear(Banco.mercado.plataformas)
	pendencias.append({"tipo": "janela", "filme": f.id, "titulo": "Depois do cinema",
		"texto": "%s saiu de cartaz com %s de bilheteria mundial. Como explorar o filme agora?" % [f.titulo, dinheiro(f.bilheteria)],
		"opcoes": [
			{"t": "Exclusividade para a " + pl, "det": dinheiro(v) + " agora", "v": v, "sem": 0, "pl": pl},
			{"t": "Aluguel digital e TV", "det": dinheiro(v * 1.2) + " em 40 semanas", "v": v * 1.2, "sem": 40, "pl": "digital e TV"},
			{"t": "Guardar os direitos no catálogo", "det": dinheiro(v * 1.5) + " em três anos", "v": v * 1.5, "sem": 156, "pl": "catálogo próprio"}]})


func _vender_janela(f: Dictionary, op: Dictionary) -> String:
	f.streaming = op.pl
	if op.sem == 0:
		receber(op.v)
		f.receita += op.v
	else:
		recebiveis.append({"filme": f.id, "valor": op.v / op.sem, "semanas": op.sem})
	return "Acordo fechado para %s." % f.titulo


## Depois da carreira do filme: fama do elenco, prestígio do estúdio, franquia e moda do gênero.
func _repercutir(f: Dictionary, peso: float) -> void:
	var retorno: float = f.bilheteria / maxf(1.0, Producao.custo_total(f) * 2.3)
	var exito := clampf(log(maxf(0.08, retorno)) * 2.6, -4.0, 5.0) if f.bilheteria > 0 else 0.0
	var arte: float = (f.critica - 60.0) * 0.07
	for p in f.papeis:
		_subir_fama(p.ator, (exito * 0.75 + arte) * peso * maxf(0.25, p.peso), f)
	_subir_fama(f.diretor, (exito * 0.55 + arte * 1.4) * peso, f)
	var dp: float = (arte * 0.55 + exito * 0.3) * peso
	if f.estudio == "jogador":
		dp *= (100.0 - estudio.prestigio) / 42.0 if dp > 0 else 1.0
		estudio.prestigio = clampf(estudio.prestigio + dp, 1.0, 100.0)
		for p in f.papeis:
			mudar_relacao(p.ator, clampf(exito * 1.5 + arte * 2.0, -6.0, 12.0))
		mudar_relacao(f.diretor, clampf(exito * 1.5 + arte * 2.0, -6.0, 12.0))
		var saldo := "deu lucro" if lucro(f) + valor_janela(f) > 0 else "não se pagou nas salas"
		noticia("estudio", "%s fecha a carreira nos cinemas com %s e %s." % [f.titulo, dinheiro(f.bilheteria), saldo], f.id)
	else:
		rivais[f.estudio].prestigio = clampf(rivais[f.estudio].prestigio + dp * 0.5, 30.0, 95.0)
	demanda[f.genero] = clampf(demanda[f.genero] + exito * 0.008, 0.65, 1.4)
	if f.franquia != "" and franquias.has(f.franquia):
		franquias[f.franquia].forca = lerpf(franquias[f.franquia].forca, clampf(f.publico + exito * 5.0, 5, 100), 0.6)


func _subir_fama(id: String, v: float, f: Dictionary) -> void:
	if not vivos.has(id):
		return
	var e: Dictionary = vivos[id]
	# Quanto mais alta a fama, mais difícil subir; a queda pesa menos para quem já é lenda.
	v *= (100.0 - e.fama) / 34.0 if v > 0 else 0.55
	e.fama = clampf(e.fama + v, 8.0, 99.0)
	e.var = v
	e.filmes.append(f.id)


func _resenhar(f: Dictionary) -> void:
	var faixas := [
		[80, ["Um dos grandes filmes do ano.", "Cinema em estado raro, com um elenco inspirado.", "Fica na cabeça por dias."]],
		[65, ["Firme e bem conduzido, com momentos fortes.", "Cumpre o que promete e às vezes surpreende.", "Vale a ida ao cinema."]],
		[50, ["Tem boas ideias, mas perde o fôlego.", "Irregular. O elenco segura as pontas.", "Agrada mais do que impressiona."]],
		[0, ["Longo, confuso e sem alma.", "Muito dinheiro na tela e pouca história.", "Difícil defender."]]]
	var veic: Array = Banco.mercado.veiculos.duplicate()
	f.resenhas = []
	for i in 3:
		var v: String = veic.pop_at(rng.randi() % veic.size())
		var nota := int(clampf(f.critica + rng.randfn(0, 9), 2, 100))
		for fx in faixas:
			if nota >= fx[0]:
				var livres: Array = fx[1].filter(func(t): return not f.resenhas.any(func(r): return r.txt == t))
				f.resenhas.append({"v": v, "nota": nota, "txt": sortear(livres)})
				break


# ---------- rivais

func _novo_filme_rival(id: String, adiantado := false) -> void:
	var rv: Dictionary = rivais[id]
	var g: String = sortear(rv.foco) if rng.randf() < 0.72 else sortear(Banco.generos.keys())
	var r := Roteiro.criar(self, g, 40.0 + rv.prestigio * 0.32 + rng.randfn(0, 10))
	var f := Producao.criar(self, r, id)
	f.orcamento = float(Banco.generos[g].orc) * clampf(exp(rng.randfn(-0.15, 0.5)), 0.3, 2.2) * clampf(rv.caixa / 500.0, 0.55, 1.15)
	f.diretor = _escolher(f, {}, "diretor")
	if f.diretor == "":
		return
	f.dir_cache = Elenco.cache_base(vivos[f.diretor].fama) * 0.5
	for p in f.papeis:
		p.ator = _escolher(f, p, "ator")
		if p.ator == "":
			return
		p.cache = Elenco.cache_base(vivos[p.ator].fama) * p.peso * 0.8
	Producao.sinal_verde(self, f)
	if adiantado:
		f.fase = sortear(Producao.FASES)
		f.semana_fase = rng.randi() % int(f.prazo[f.fase])
	filmes[f.id] = f
	if vivos[f.papeis[0].ator].fama > 80:
		noticia("elenco", "%s vai estrelar %s, da %s." % [pessoa(f.papeis[0].ator).nome, f.titulo, rv.nome], f.id)


## Amostra o elenco livre e fica com quem serve melhor dentro do orçamento.
func _escolher(f: Dictionary, papel: Dictionary, tipo: String) -> String:
	var ids := vivos.keys()
	var teto: float = f.orcamento * (0.3 * papel.get("peso", 0.6) + 0.03)
	var melhor := ""
	var nota := -1e9
	var vistos := 0
	for i in 400:
		var id: String = ids[rng.randi() % ids.size()]
		if pessoa(id).papel != tipo or not Elenco.livre(self, id) or (tipo == "ator" and (not Elenco.serve(self, id, papel) or f.papeis.any(func(p): return p.ator == id))):
			continue
		var custo: float = Elenco.cache_base(vivos[id].fama) * papel.get("peso", 0.5)
		var n: float = Elenco.encaixe(self, id, f, papel) if tipo == "ator" else Elenco.encaixe_direcao(self, id, f)
		n += vivos[id].fama * 0.3 - maxf(0.0, custo / teto - 1.0) * 30.0
		if n > nota:
			nota = n
			melhor = id
		vistos += 1
		if vistos >= 14:
			break
	return melhor


func _agendar_rival(f: Dictionary) -> void:
	var mk: float = f.orcamento * rng.randf_range(0.3, 0.55) + 2.0
	var ch := ["digital", "tv", "imprensa", "festival"]
	var bons := ch.filter(func(c): return f.genero in Banco.mercado.marketing[c].bom)
	for c in ch:
		f.marketing[c] = mk * (0.7 / bons.size() if c in bons else 0.3 / maxf(1.0, 4.0 - bons.size()))
	f.estreia = "massivo" if f.orcamento > 85.0 else ("amplo" if f.orcamento > 9.0 else "limitado")
	f.gasto += mk
	rivais[f.estudio].caixa -= mk
	# Procura a melhor janela das próximas semanas olhando quem já marcou data.
	var melhor := -1.0
	for s in range(semana + 2, semana + 16):
		var n: float = Bilheteria.temporada(s % 52).mult + rng.randf() * 0.25
		for o in filmes.values():
			if o.fase == "pronto" and o.data >= 0 and absi(o.data - s) <= 1:
				n -= 0.12 if o.genero == f.genero else 0.06
		if n > melhor:
			melhor = n
			f.data = s


# ---------- calendário anual

func _virada_de_ano() -> void:
	for id in vivos:
		var e: Dictionary = vivos[id]
		if e.aposentado:
			continue
		var i := Elenco.idade(self, id)
		if e.ocupado < semana - 104:
			e.fama = maxf(8.0, e.fama - rng.randf_range(0.0, 0.9))
		if i > 80 and e.ocupado <= semana and rng.randf() < (i - 78) * 0.018:
			e.aposentado = true
			if e.fama > 70:
				noticia("elenco", "%s anuncia aposentadoria do cinema." % pessoa(id).nome)
	for i in 14:
		_novato("ator" if i < 12 else "diretor")
	for r in rivais.values():
		r.caixa = maxf(r.caixa, 180.0)
	# Filme antigo de rival fica só como registro leve.
	for id in filmes.keys():
		var f: Dictionary = filmes[id]
		if f.estudio != "jogador" and f.fase == "catalogo" and f.lancado < semana - 156 and f.bilheteria < 300.0 and f.premios.is_empty():
			for p in f.papeis:
				vivos[p.ator].filmes.erase(id)
			vivos[f.diretor].filmes.erase(id)
			filmes.erase(id)


## Talento fictício que renova o mercado. Nenhum novato usa nome de gente real de propósito.
func _novato(papel: String) -> void:
	var sexo: String = "M" if rng.randf() < 0.5 else "F"
	var sobren := ["Amaral", "Bastos", "Castel", "Duarte", "Eklund", "Farias", "Giraud", "Hartwell", "Ishida", "Jansen", "Kowal", "Lacerda", "Mbeki", "Navarro", "Okoye", "Prado", "Quintela", "Rasmus", "Sandoval", "Tavares", "Ueda", "Valente", "Wexler", "Ximenes", "Yoon", "Zanetti"]
	var id := novo_id("n")
	var t := int(clampf(rng.randfn(66, 11), 38, 96))
	var fortes := []
	while fortes.size() < 3:
		var g: String = sortear(Banco.generos.keys())
		if g not in fortes:
			fortes.append(g)
	var gen := {}
	for g in Banco.generos:
		gen[g] = int(clampf(t * 0.62 + rng.randf_range(-8, 8) if g not in fortes else t * 0.6 + 34 - 5 * fortes.find(g), 10, 99))
	var at := {}
	for a in (["atuacao", "carisma", "versatilidade", "humor", "fisico", "voz"] if papel == "ator" else ["visao", "elenco", "ritmo", "tecnica", "publico"]):
		at[a] = int(clampf(t + rng.randfn(-4, 10), 15, 98))
	var pais: String = sortear(Banco.regiao_do_pais.keys())
	var nome := "%s %s" % [sortear(Banco.roteiros.personagens[sexo]), sortear(sobren)]
	var idade := rng.randi_range(18, 30) if papel == "ator" else rng.randi_range(25, 40)
	novatos[id] = {"id": id, "papel": papel, "nome": nome, "nasc": ano() - idade, "pais": pais, "sexo": sexo, "talento": t, "fama": 20, "fortes": fortes,
		"filmes": [], "oscars": 0, "generos": gen, "atrib": at, "bio": "Talento novo, criado pelo jogo. Chegou ao mercado em %d, aos %d anos." % [ano(), idade],
		"bio_url": "", "foto": "", "credito": null, "ficticio": true}
	vivos[id] = _vivo(rng.randf_range(14, 40))


const CATEGORIAS := {"filme": "Melhor filme", "direcao": "Melhor direção", "ator": "Melhor ator", "atriz": "Melhor atriz", "coadjuvante": "Melhor atuação coadjuvante", "roteiro": "Melhor roteiro"}


func _indicar() -> void:
	var de := semana - 8 - 52
	var base := filmes.values().filter(func(f): return f.lancado > de and f.lancado <= semana - 8 and f.critica > 0)
	indicados = {"ano": ano() - 1, "campanha": 0.0, "cat": {}}
	for c in CATEGORIAS:
		var lista := []
		for f in base:
			var n := _nota_premio(f, c)
			if n.nota > 0:
				lista.append({"f": f.id, "p": n.p, "nota": n.nota + rng.randfn(0, 3.0)})
		lista.sort_custom(func(a, b): return a.nota > b.nota)
		indicados.cat[c] = lista.slice(0, 5)
	var minhas := 0
	for c in indicados.cat:
		for i in indicados.cat[c]:
			if filmes[i.f].estudio == "jogador":
				minhas += 1
	if indicados.cat.filme:
		noticia("premio", "Saem os indicados ao Prêmio Lumen. %s lidera entre os filmes." % filmes[indicados.cat.filme[0].f].titulo)
	if minhas:
		estudio.prestigio = minf(100.0, estudio.prestigio + minhas * 0.5)
		pendencias.append({"tipo": "campanha", "titulo": "Temporada de prêmios", "texto": "Seu estúdio tem %d indicaç%s ao Prêmio Lumen. Vale investir numa campanha?" % [minhas, "ão" if minhas == 1 else "ões"], "opcoes": [
			{"t": "Campanha completa", "det": dinheiro(6.0), "custo": 6.0, "forca": 6.0, "r": "Sessões, anúncios e entrevistas por três semanas."},
			{"t": "Campanha discreta", "det": dinheiro(1.5), "custo": 1.5, "forca": 2.5, "r": "Algumas sessões para votantes."},
			{"t": "Deixar o filme falar", "det": "sem custo", "custo": 0.0, "forca": 0.0, "r": "Sem campanha neste ano."}]})


func _nota_premio(f: Dictionary, c: String) -> Dictionary:
	match c:
		"filme": return {"nota": f.critica, "p": ""}
		"direcao": return {"nota": f.critica * 0.6 + f.get("dir_nota", 0.0) * 0.4, "p": f.diretor}
		"roteiro": return {"nota": f.critica * 0.4 + f.q_roteiro * 0.4 + f.original * 0.2, "p": ""}
	var melhor := {"nota": 0.0, "p": ""}
	for p in f.papeis:
		var princ: bool = p.peso >= 0.7
		if p.ator == "" or princ == (c == "coadjuvante") or (c == "ator" and p.sexo != "M") or (c == "atriz" and p.sexo != "F"):
			continue
		var n: float = f.critica * 0.45 + Elenco.encaixe(self, p.ator, f, p) * 0.3 + pessoa(p.ator).atrib.atuacao * 0.25
		if n > melhor.nota:
			melhor = {"nota": n, "p": p.ator}
	return melhor


func _premiar() -> void:
	if not indicados.has("cat"):
		return
	var quadro := {"ano": indicados.ano, "cat": {}}
	for c in indicados.cat:
		var melhor := {}
		var nota := -1.0
		for i in indicados.cat[c]:
			if not filmes.has(i.f):
				continue
			var n: float = i.nota + rng.randfn(0, 3.5) + (indicados.campanha if filmes[i.f].estudio == "jogador" else 2.0)
			if n > nota:
				nota = n
				melhor = i
		if melhor.is_empty():
			continue
		var f: Dictionary = filmes[melhor.f]
		f.premios.append(CATEGORIAS[c])
		quadro.cat[c] = {"f": f.id, "p": melhor.p, "titulo": f.titulo, "nome": pessoa(melhor.p).nome if melhor.p != "" else "", "estudio": f.estudio}
		if melhor.p != "":
			vivos[melhor.p].premios += 1
			vivos[melhor.p].fama = minf(99.0, vivos[melhor.p].fama + (99.0 - vivos[melhor.p].fama) * 0.16)
		if f.estudio == "jogador":
			estudio.prestigio = minf(100.0, estudio.prestigio + (4.0 if c == "filme" else 1.5))
		else:
			rivais[f.estudio].prestigio = minf(95.0, rivais[f.estudio].prestigio + 0.6)
	premiacoes.push_front(quadro)
	if quadro.cat.has("filme"):
		noticia("premio", "%s vence o Prêmio Lumen de melhor filme." % quadro.cat.filme.titulo, quadro.cat.filme.f)
	indicados = {}


# ---------- mercado de roteiros e metas

func _renovar_roteiros(alvo: int) -> void:
	if roteiros.size() >= alvo:
		roteiros.pop_front()
		roteiros.pop_front()
	while roteiros.size() < alvo:
		roteiros.append(Roteiro.criar(self))


const METAS := {
	"estreia": "Lançar o primeiro filme", "lucro": "Ter lucro com um filme", "cem": "Passar de US$ 100 milhões de bilheteria com um filme",
	"astro": "Contratar alguém com fama 90 ou mais", "critica": "Lançar um filme com 80 ou mais na crítica", "lumen": "Vencer o Prêmio Lumen de melhor filme",
	"franquia": "Lançar uma continuação", "bilhao": "Passar de US$ 1 bilhão de bilheteria com um filme", "prestigio": "Chegar a 90 de prestígio"}


func _conferir_conquistas() -> void:
	for f in meus():
		if f.lancado < 0:
			continue
		_meta("estreia", true)
		_meta("lucro", f.fase == "catalogo" and lucro(f) > 0)
		_meta("cem", f.bilheteria >= 100.0)
		_meta("bilhao", f.bilheteria >= 1000.0)
		_meta("critica", f.critica >= 80.0)
		_meta("franquia", int(f.parte) > 1)
		_meta("lumen", CATEGORIAS.filme in f.premios)
		_meta("astro", f.papeis.any(func(p): return vivos[p.ator].fama >= 90.0))
	_meta("prestigio", estudio.prestigio >= 90.0)


func _meta(id: String, ok: bool) -> void:
	if ok and not conquistas.has(id):
		conquistas[id] = semana
		noticia("estudio", "Meta cumprida: %s." % METAS[id].to_lower())
