class_name Visual
extends RefCounted
## O visual de quem funda o estúdio: modelos prontos, visuais guardados e o que entra em cada troca.
## Um visual é {ficha, roupa}. Os guardados ficam fora da partida e servem para qualquer carreira.

const LUGARES := 6
const DE_ROSTO := ["fem", "altura", "peso", "pele", "subtom", "olhos", "semente", "musculo", "dorso", "busto", "cintura", "quadril", "pernas", "textura", "vitiligo", "sardas", "gris_ini", "calv_ini", "calv_vel", "assimetria"]
## Cada modelo troca só o que é estilo. Rosto, corpo e tom de pele continuam da pessoa.
const MODELOS := [
	["Dia de set", 1960, "varsity", {"chapeu": "bone", "chapeu_cor": "24405c", "adereco": "visor", "oculos": ""}, {"expr": "determinado", "pose": "uma_mao", "fundo": 11, "cena": "estudio"}],
	["Sala da presidência", 1920, "terno_risca", {"oculos": "fino", "oculos_cor": "b9995c"}, {"expr": "serio", "pose": "cruzados", "fundo": 0, "cena": "retrato"}],
	["Tapete vermelho", 1930, "smoking", {"colar": "corrente", "metal": "ouro", "brinco": 1}, {"expr": "charme", "pose": "cintura", "fundo": 6, "cena": "quente"}],
	["Noite de gala", 1930, "gala", {"colar": "perolas", "brinco": 2, "batom": 0.95, "batom_cor": "b3202c", "delineado": 0.6}, {"expr": "charme", "pose": "cintura", "fundo": 7, "cena": "quente"}],
	["Cineclube", 1950, "blazer", {"oculos": "tartaruga", "adereco": "cachecol", "adereco_cor": "a8442c"}, {"expr": "sorriso", "pose": "relaxado", "fundo": 9, "cena": "retrato"}],
	["Ilha de edição", 1970, "moletom", {"oculos": "grande", "oculos_cor": "22242a", "adereco": "fone"}, {"expr": "neutro", "pose": "relaxado", "fundo": 4, "cena": "noite"}],
	["Rock de garagem", 1968, "couro", {"piercing": "sobrancelha", "tatu_pescoco": "rosa", "colar": "grossa", "metal": "prata", "delineado": 0.5, "delineado_cor": "15100f"}, {"expr": "serio", "pose": "cruzados", "fundo": 1, "cena": "drama"}],
	["Autor de vanguarda", 1960, "camisa", {"oculos": "redondo", "oculos_cor": "22242a", "chapeu": "gorro", "chapeu_cor": "2b2c31"}, {"expr": "neutro", "pose": "queixo", "fundo": 8, "cena": "estudio"}],
	["Era de ouro", 1920, "colete", {"chapeu": "fedora", "chapeu_cor": "4a3a2c", "oculos": ""}, {"expr": "charme", "pose": "uma_mao", "fundo": 3, "cena": "drama"}],
	["Faroeste", 1920, "xadrez", {"chapeu": "cowboy", "chapeu_cor": "7a5230", "adereco": "lenco", "adereco_cor": "a83240"}, {"expr": "determinado", "pose": "cintura", "fundo": 9, "cena": "quente"}],
	["Verão em Cannes", 1965, "linho", {"oculos": "aviador", "chapeu": "palha", "chapeu_cor": "d9bf8a"}, {"expr": "riso", "pose": "relaxado", "fundo": 10, "cena": "quente"}],
	["Cor no cabelo", 1980, "oversized", {"mecha": "e0559a", "piercing": "narina", "colar": "gargantilha", "metal": "prata"}, {"expr": "charme", "pose": "uma_mao", "fundo": 12, "cena": "noite"}]]
## O que um modelo limpa antes de vestir, para dois modelos não se misturarem.
const ESTILO := {"oculos": "", "oculos_cor": "", "lente": "", "chapeu": "", "chapeu_cor": "3a2a20", "adereco": "", "colar": "", "brinco": 0, "piercing": "", "tatu_pescoco": "", "mecha": "", "delineado": 0.0}


static func modelos(ano: int) -> Array:
	return MODELOS.filter(func(x): return ano >= x[1])


static func roupa_no_ano(quer: String, ano: int) -> String:
	var v := EditorFundador.roupas_de(ano)
	for k in [quer, "camisa", "colete"]:
		if k in v: return k
	return v[0]


static func modelo(d: Dictionary, x: Array, ano: int) -> Dictionary:
	var f: Dictionary = d.ficha.duplicate(true)
	f.merge(ESTILO, true)
	f.merge(x[3], true)
	f.erase("traje")
	f.retrato = x[4].duplicate()
	return {"ficha": f, "roupa": roupa_no_ano(x[2], ano)}


static func de(d: Dictionary) -> Dictionary:
	return {"ficha": d.ficha.duplicate(true), "roupa": d.roupa}


static func _arquivo() -> String:
	return Mundo.PASTA.path_join("visuais.json")


static func guardados() -> Array:
	var x = JSON.parse_string(FileAccess.get_file_as_string(_arquivo())) if FileAccess.file_exists(_arquivo()) else null
	var v := []
	for g in x if x is Array else []:
		if g is Dictionary and g.get("ficha") is Dictionary and g.has("nome") and g.has("roupa"): v.append({"nome": str(g.nome), "roupa": str(g.roupa), "ficha": _limpa(g.ficha)})
	return v


## O JSON devolve tudo como número quebrado e pode ter sido editado à mão: campo desconhecido ou de outro tipo sai.
static func _limpa(f: Dictionary) -> Dictionary:
	var base := Fisico.nova(float(f.get("fem", 0.5)))
	for k in f:
		var v = f[k]
		if base.has(k):
			if base[k] is String and v is String: base[k] = v
			elif base[k] is int and v is float: base[k] = int(v)
			elif base[k] is float and v is float: base[k] = v
		elif v is float or v is String: base[k] = int(v) if k == "pintas" else v
		elif v is Dictionary and k in ["retrato", "traje"]: base[k] = v
	if not Cabelo.ESTILOS.has(base.cabelo): base.cabelo = "lado"
	return base


static func guarda(nome: String, d: Dictionary) -> String:
	var v := guardados()
	v = v.filter(func(x): return x.nome != nome)
	if v.size() >= LUGARES: return "Os %d lugares estão ocupados. Apague um visual antes." % LUGARES
	v.append({"nome": nome, "roupa": d.roupa, "ficha": d.ficha})
	return _grava(v)


static func apaga(nome: String) -> String:
	return _grava(guardados().filter(func(x): return x.nome != nome))


static func _grava(v: Array) -> String:
	DirAccess.make_dir_recursive_absolute(Mundo.PASTA)
	var a := FileAccess.open(_arquivo(), FileAccess.WRITE)
	if a == null: return "Não foi possível guardar o visual. Confira o espaço livre."
	a.store_string(JSON.stringify(v))
	return ""
