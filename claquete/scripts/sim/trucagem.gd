class_name Trucagem
extends RefCounted
## Um único evento por cena e uma camada de atmosfera. A cópia fixa as escolhas de cada plano.
const ELENCO := {"":"Sem intervenção","aparece":"Aparição","fantasma":"Fantasma","espirito":"Espírito de luz","sangue":"Sangue","gore":"Gore de criatura","heroi":"Super-herói","portal":"Portal","explosao":"Explosão","raio":"Descarga elétrica","nudez":"Nudez artística"}
const AR := {"":"Natural","chuva":"Chuva","cinzas":"Cinzas","lumes":"Vagalumes","neve":"Neve","tempestade":"Tempestade"}
const LADO := ["Esquerda","Centro","Direita"]
const FORCA := ["Sutil","Média","Intensa"]
const ADULTOS := ["gore","nudez"]
const PALCO := {"tipo":"","ar":"","lado":1,"forca":1,"entrada":0}

## Os efeitos que aparecem para escolher: na edição da loja, os adultos nem são mostrados.
static func elenco() -> Dictionary:
	var d := ELENCO.duplicate()
	if Bastidores.niveis().size() < 3: for k in ADULTOS: d.erase(k)
	return d

static func impedimento(m: Mundo, f: Dictionary, tipo: String) -> String:
	if tipo not in ELENCO: return "Efeito desconhecido."
	if tipo in ADULTOS:
		if not Bastidores.adulto(m):return "Requer a opção Com polêmicas e temas adultos no início da carreira."
		if f.get("publico","")!="18": return "Disponível em produções com classificação 18."
	if tipo=="sangue" and f.get("publico","") not in ["16","18"]:return "Disponível em produções com classificação 16 ou 18."
	return ""

static func sugestao(m: Mundo,f: Dictionary,k: int) -> Dictionary:
	var c: Dictionary=f.cenas[k]
	var e:=PALCO.duplicate()
	var a:=int(c.get("slot",0))
	var g:String=f.genero
	if g=="terror" or "sobrenatural" in f.get("temas",[]):
		e.lado=0 if k%2==0 else 2
		if a==1:e.tipo="espirito"
		if a==3:e.tipo="fantasma"
		if a==5 or c.get("tipo","")=="susto":e.tipo="aparece"
		if a in [2,5] and c.get("ext",false):e.ar="tempestade"
		if a==4 and f.get("adulto",{}).get("tom","")=="sangue" and not impedimento(m,f,"sangue"):e.tipo="sangue"
	elif g=="fantasia" and a in [2,5]:
		e.tipo="portal" if a==5 else "espirito"
		e.ar="lumes"
	elif g in ["acao","ficcao"] and a==5 and c.get("ext",false):
		e.tipo="explosao" if g=="acao" else "raio"
		e.ar="cinzas"
	return e

static func cena(m: Mundo, f: Dictionary, k: int) -> Dictionary:
	var manual: Dictionary=f.get("corte",{}).get("efeitos",{})
	var e:Dictionary=manual[str(k)].duplicate() if manual.has(str(k)) else sugestao(m,f,k)
	if impedimento(m,f,e.tipo):e.tipo=""
	return e

static func anotar(m: Mundo,f: Dictionary,k: int,op: Dictionary) -> bool:
	if f.get("fase","")!="pos" or k<0 or k>=f.cenas.size(): return false
	var e:=PALCO.merged(op,true)
	if impedimento(m,f,e.tipo) or not AR.has(e.ar):return false
	for coord in ["lado","forca","entrada"]:e[coord]=clampi(int(e[coord]),0,2)
	f.corte.get_or_add("efeitos",{})[str(k)]=e
	return true

static func aplicar(m: Mundo,f: Dictionary,cortes: Array,anuncio: bool) -> void:
	var feitos:={}
	for p in cortes:
		if p.t!="quadro" or p.get("cena",-1) not in range(f.cenas.size()):continue
		var k:int=p.cena
		var e:=cena(m,f,k)
		if feitos.has(k) or (anuncio and e.tipo in ADULTOS):e.tipo=""
		if e.tipo or e.ar:p.fx=e
		feitos[k]=true

static func trailer(m: Mundo,f: Dictionary,tr: Dictionary,i: int,e: Dictionary)->bool:
	if tr.get("solto",-1)>=0 or i<0 or i>=tr.cortes.size() or tr.cortes[i].t!="quadro":return false
	var op:=PALCO.merged(e,true)
	if impedimento(m,f,op.tipo) or op.ar not in AR:return false
	for x in ["lado","forca","entrada"]:op[x]=clampi(int(op[x]),0,2)
	tr.cortes[i].fx=op
	return true
