extends RefCounted
## Direção de arte do acervo. Uma ficha é uma receita de desenho, nunca a reprodução de uma imagem.
## Guias e mapas chegam do pipeline. Se faltar a base, a oficina de cartazes continua disponível.

const CORES := {
	"Q220741": ["3b120f", "b23416", "ffdf94", "ff9b13"],
	"Q1054036": ["3f251d", "be8153", "ffeabb", "ba5429"],
	"Q61448040": ["071e22", "18615b", "eef3df", "89b453"],
	"Q790457": ["071523", "216468", "fff2d4", "99152c"],
	"Q1079": ["101912", "5c6c2b", "ffdf70", "f2ab0f"],
	"Q47703": ["0a090a", "482b23", "fff3d9", "daa052"],
	"Q189505": ["041e36", "0a72a5", "f7f6eb", "cd301f"],
	"Q19798734": ["100e21", "313466", "ffccae", "ee3834"],
	"Q106582931": ["0d2729", "207e78", "f5e9d4", "ed336b"]
}


static func guia(o: Dictionary) -> Dictionary:
	var a: Dictionary = Banco.artes
	if not a or not o.has("i") or not String(o.id).begins_with("Q"): return {}
	var mapa: Array = a.series if o.get("serie", false) else a.filmes
	if o.i < 0 or o.i >= mapa.size(): return {}
	var k := int(mapa[o.i])
	var q: String = a.ordem[k >> 8]
	var t: int = k & 255
	return {"q": q, "arte": a.guias[q], "propria": o.id == q, "tema": a.temas[t - 1] if t else []}


## Nas produções da casa só oferecemos referências da época já lançadas.
static func referencias(d: Dictionary, serie: bool, ano: int, lote := 0) -> Array:
	var lista := []
	var i := Banco.GEN.find(d.genero)
	for q in Banco.artes.get("guias", {}):
		var g: Array = Banco.artes.guias[q]
		if g[7] > ano or bool(g[8]) != serie: continue
		var pontos := (55 if int(g[10]) == i else 0) + (15 if g[9] == d.pais else 0) - mini(50, ano - int(g[7]))
		lista.append([q, pontos + (absi(hash([q, d.titulo, lote])) % (33 if lote == 0 else 94))])
	lista.sort_custom(func(x,y): return x[1] > y[1])
	return lista.slice(0, 6).map(func(x): return x[0])


static func assinar(e: Dictionary, q: String, propria := false, tema := [], ano := 2027, familia := true) -> Dictionary:
	if not Banco.artes.get("guias", {}).has(q): return e
	var g: Array = Banco.artes.guias[q]
	var s := absi(int(e.semente))
	var para_outra := not propria and familia
	e.referencia = q
	e.estudo = propria
	e.cores = CORES.get(q, []).duplicate()
	e.pal = g[0]
	e.fonte = g[3]
	e.efeito = "sombra" if s % 3 == 0 else "liso"
	if not para_outra or e.fmt in ["vertical", "escada", "arco", "caixa"]: e.fmt = "bloco"
	e.fmt = "bloco" if e.titulo.length() > 18 else e.fmt
	if not para_outra:
		e.fundo = g[1]
		e.motivo = g[2]
		e.comp = g[4]
	elif tema:
		e.motivo = tema[0]
		e.fundo = tema[1]
		e.comp = "motivo" if s % 4 else "vista"
	elif s % 3 == 0:
		e.fundo = g[1]
	# Não levar logotipos, slogans, créditos ou personagens da obra de referência para outra.
	if e.comp == "silhueta" and not e.pers: e.comp = "vista"
	if propria:
		# Alguns créditos da base são participações. Evitar apresentá-los como protagonistas.
		if q in ["Q1079","Q790457","Q44578","Q106582931"]: e.nomes = []
		if q == "Q83495": e.fonte = "Michroma"
		if q == "Q189505": e.cor_t = 2
		if q == "Q19798734": e.cor_t = 3
		if q == "Q1079": e.fonte = "Anton"
	if e.comp in ["motivo", "vista", "silhueta"]:
		e.mt = (1.12 + 0.035 * (s % 8)) if e.comp == "motivo" else (0.33 + (s % 5) * 0.065)
		e.mx = 1.0 if e.comp != "vista" else (0.48 if s % 2 else 1.52)
		e.my = 1.12 if e.comp == "motivo" else 0.84
		e.mc = 3 if e.fundo not in Capa.CLAROS else 0
		e.ty = 0.785
		e.tam = 0.96
		e.luz = "nenhuma"
		e.clima = ""
		e.trato = "cinema"
		e.tecnica = ""
		e.textura = "grao" if ano >= 1960 else "papel"
		e.moldura = "nenhuma"
		e.erase("ideia_visual")
	return e


static func catalogo(d: Dictionary, o: Dictionary) -> Dictionary:
	var x := guia(o)
	var s := hash([o.id, o.titulo, o.get("serie", false)])
	if not x:
		var lista := referencias(d, o.get("serie", false), d.ano)
		if not lista: return Cartaz.sugerir(d, s)
		var k: String = o.get("arte_guia", lista[0])
		return assinar(Cartaz.sugerir(d, s, "motivo"), k, false, [], d.ano, false)
	var comp: String = x.arte[4]
	if not x.propria:
		comp = ["motivo", "vista", "silhueta", "porta", "motivo", "vista", "miudo", "reflexo", "queda"][absi(s) % 9]
	var e := Cartaz.sugerir(d, s, comp)
	if not x.propria and not x.tema and comp in ["vista", "motivo"]:
		var motivos: Array = Banco.capas.generos[d.genero].motivo
		e.motivo = motivos[e.semente % motivos.size()]
	return assinar(e, x.q, x.propria, x.tema, d.ano)


static func legenda(o: Dictionary, ano: int) -> String:
	var x := guia(o)
	if not x: return ""
	var g: Array = x.arte
	if x.propria: return "Arte interpretada para esta obra · " + g[5] + "."
	var fonte := "Paleta e tipografia inspiradas em %s (%d)." % [g[6], g[7]] if g[7] <= ano else "Composição inspirada em cartazes do acervo."
	if x.tema: fonte += " Motivo do título · " + String(Motivos.TODOS[x.tema[0]]).to_lower() + "."
	return "Releitura do acervo · " + fonte
