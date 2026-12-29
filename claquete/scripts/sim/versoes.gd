class_name Versoes
extends RefCounted
## As várias capas do mesmo filme: teaser, uma por personagem, cartaz de arte, internacional, pintado, retrô, meia-noite, edição de
## aniversário e o que se compra para ter em casa. Todas saem da ficha oficial, com a cor e a letra da campanha.

const NOMES := {"teaser": "Teaser", "personagem": "Por personagem", "final": "Cartaz final", "arte": "Cartaz de arte", "fora": "Internacional", "pintado": "Pintado à mão", "retro": "Se fosse dos anos %d", "meianoite": "Sessão da meia-noite", "olhos": "Só os olhos",
	"simbolo": "Minimalista", "aniversario": "Edição de %d anos"}
const TEASERS := ["au_camadas", "au_corredor", "au_lua", "au_sombra", "au_porta", "motivo", "au_holofote", "au_monstro", "au_labirinto", "au_iris", "au_trilho", "silhueta"]
const SOZINHO := ["gigante", "au_tarja", "au_quadro", "real_penumbra", "real_contorno", "au_vitral", "au_barras", "au_figurinha", "meio", "au_termica"]
const ARTE := ["au_quadro", "au_campo", "au_passos", "au_camadas", "au_guardachuvas", "au_flores", "au_linhas", "au_teia", "au_geometria", "au_contato", "au_fosforos"]


## Todas as versões que fazem sentido no ano pedido. Devolve [{e, txt}].
static func campanha(d: Dictionary, base: Dictionary, semente: int, ano: int) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = semente
	var v := []
	base = base.duplicate(true)
	base.erase("caixa")
	v.append({"e": base, "txt": NOMES.final})
	var G: Dictionary = Banco.capas.generos[d.genero].comp
	var pode := func(l: Array) -> Array:
		var q := l.filter(func(k): return Banco.capas.composicoes.has(k) and int(Banco.capas.composicoes[k][1]) <= d.pers.size() and k != base.comp and (not d.get("mirim", false) or Mirins.capa_cabe(k)) and (Banco.capas.composicoes[k].size() < 4 or int(Banco.capas.composicoes[k][3]) <= d.ano))
		var bons := q.filter(func(k): return G.has(k))
		return bons if bons.size() > 1 else q
	# teaser: uma imagem, o título e a data
	var te: Array = pode.call(TEASERS)
	for i in 2:
		var t := _veste(d, base, r, te.pop_at(r.randi() % te.size()) if te.size() else "motivo")
		t.nomes = []
		t.ficha = []
		if t.frase == "": t.frase = base.frase
		v.append({"e": t, "txt": NOMES.teaser if i == 0 else "Segundo teaser"})
	# um por personagem: a mesma ideia, uma cor para cada pessoa
	if d.pers.size() > 1:
		var so: Array = pode.call(SOZINHO)
		var k: String = so[r.randi() % so.size()]
		var molde := {}
		for i in mini(4, d.pers.size()):
			var q := d.duplicate()
			q.pers = [d.pers[i]]
			var p := _veste(q, base, r, k)
			if molde:
				var pers: Array = p.pers
				p = molde.duplicate(true)
				p.pers = pers
			else: molde = p.duplicate(true)
			p.cores = _gira(Capa.cores(base), i * 0.17)
			p.nomes = [d.nomes[i]] if i < d.nomes.size() else []
			p.ficha = []
			v.append({"e": p, "txt": "%s %d" % [NOMES.personagem, i + 1]})
	var ar: Array = pode.call(ARTE)
	var a := _veste(d, base, r, ar[r.randi() % ar.size()])
	a.nomes = base.nomes
	a.frase = ""
	v.append({"e": a, "txt": NOMES.arte})
	# outra escola, com letra e cor próprias
	for z in [["fora", d.ano, ""], ["pintado", d.ano, ["aquarela", "gravura"][r.randi() % 2]], ["retro", clampi(d.ano - [30, 40, 50, 60][r.randi() % 4], 1925, 2020), ""], ["meianoite", maxi(1975, d.ano), ["xerox", "risografia"][r.randi() % 2]]]:
		if z[0] == "meianoite" and d.get("mirim", false): continue   # sessão da meia-noite não é lugar de filme com criança
		var q := d.duplicate()
		q.ano = z[1]
		var es := Cartaz.estilos(q.ano).filter(func(x): return x.has("pal") and not x.has("real") and (not x.has("gen") or d.genero in x.gen))
		var x := Cartaz.sugerir(q, r.randi(), "", es[r.randi() % es.size()] if es.size() and z[0] != "retro" else {})
		if z[2] != "" and Impressao.NOMES.has(z[2]): x.tecnica = z[2]
		if z[0] == "meianoite": x.cores = [["0c0c0c", "4a4a4a", "f4f0e4", "ff3d6e"], ["10100e", "3f5a1f", "f2f6d8", "b8ff2e"], ["120816", "5b2380", "f6ecff", "ffd400"]][r.randi() % 3]
		Cartaz._acerta(x, q, r)
		v.append({"e": x, "txt": NOMES[z[0]] % (int(q.ano) / 10 * 10) if z[0] == "retro" else NOMES[z[0]]})
	var mi := _veste(d, base, r, "motivo")
	mi.fundo = ["liso", "claro"][r.randi() % 2]
	mi.nomes = []
	mi.moldura = "nenhuma"
	v.append({"e": mi, "txt": NOMES.simbolo})
	var idade: int = ano - int(d.ano)
	if idade >= 10:
		var x := _veste(d, base, r, base.comp)
		x.cores = ["17120a", "7a5a22", "fbf1d6", "e0b04a"]
		x.efeito = "ouro"
		x.estreia = "%d ANOS" % (idade / 5 * 5)
		x.moldura = "fina"
		v.append({"e": x, "txt": NOMES.aniversario % (idade / 5 * 5)})
	for k in Caixa.NOMES: if Caixa.existe(k, ano):
		if k == "colecao" and int(d.get("parte", 1)) < 2: continue
		var x := base.duplicate(true)
		x.caixa = k
		v.append({"e": x, "txt": Caixa.NOMES[k]})
	return v


## Composição nova com a cor, a letra e o acabamento da capa oficial.
static func _veste(d: Dictionary, base: Dictionary, r: RandomNumberGenerator, comp: String) -> Dictionary:
	var e := Cartaz.sugerir(d, r.randi(), comp)
	for k in ["pal", "cores", "trato", "fonte", "fonte2", "efeito", "titulo", "estreia", "estudio"]: if base.has(k): e[k] = base[k].duplicate() if base[k] is Array else base[k]
	Cartaz._acerta(e, d, r)
	if comp == "motivo":   # o símbolo manda: título em baixo, sem encostar nele
		e.merge({"fmt": "bloco", "ty": 0.83, "tam": 0.62, "mx": 1.0, "my": 0.86, "mt": 1.0, "giro": 0.0}, true)
	return e


static func _gira(c: Array, quanto: float) -> Array:
	return c.map(func(x: Color) -> String: return (Color.from_hsv(fposmod(x.h + quanto, 1.0), x.s, x.v) if x.s > 0.12 else x).to_html(false))
