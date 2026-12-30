class_name Constituicao
extends RefCounted
## Corpo do artista, preparação de personagem e memória visual da obra.
const PREPAROS := {"natural":["Natural",0.0,0.0],"leve":["Mais leve",-0.092,-0.05],"resistencia":["Resistência",-0.055,0.24],"forca":["Força",0.073,0.42],"volume":["Mais volume",0.124,0.015],"potencia":["Potência",0.115,0.29]}
const RETORNOS := {40:"Voltar em 40 semanas",104:"Voltar em dois anos",-1:"Manter o porte do papel"}
const MEDIDAS := ["busto","quadril","cintura","pernas","dorso"]

static func base(f: Dictionary, p: Dictionary) -> void:
	var r:=RandomNumberGenerator.new()
	r.seed=hash([f.semente,"estrutura"])
	for k in MEDIDAS:
		if not f.has(k): f[k]=0.0 if p.has("ficha_propria") else r.randf_range(-1.0,1.0)
	if not p.has("ficha_propria"):
		var porte:=absi(hash([p.id,"porte"]))%7
		if porte==0: f.musculo=maxf(0.81,f.musculo)
		elif porte==1: f.musculo=minf(0.16,f.musculo)
	# A preparação é relativa à anatomia permanente. Não altera a semente do rosto.
	var a: Dictionary=p.get("condicao",{})
	if a:
		f.peso*=1.0+float(a.get("massa",0.0))
		f.musculo=clampf(f.musculo+float(a.get("forca",0.0)),0.0,1.0)

static func medidas(p: Dictionary,ano: int) -> Vector2:
	if not p.get("ficticio",false): return Vector2(p.altura,p.peso)
	var v:=Fisico.em(Figurino.ficticia(p,ano),Figurino.idade(p,ano))
	return Vector2(roundf(v.altura),roundf(v.peso))

static func elegivel(p: Dictionary,ano: int) -> bool:
	return p.get("ficticio",false) and ano-int(p.nasc)>=18 and not p.get("morte",0)

static func alvo(p: Dictionary, tipo: String) -> Dictionary:
	var a: Array=PREPAROS.get(tipo,PREPAROS.natural)
	var aa: Dictionary=p.get("condicao",{})
	if tipo=="natural": return {"massa":aa.get("massa",0.0),"forca":aa.get("forca",0.0)}
	return {"massa":a[1],"forca":a[2]}

static func prever(p: Dictionary, tipo: String) -> Dictionary:
	return p.merged({"condicao":alvo(p,tipo)},true)

static func preparar(m: Mundo, f: Dictionary) -> void:
	for papel in f.papeis:
		var id: String=papel.ator
		if id.is_empty(): continue
		var p:=m.pessoa(id)
		if not elegivel(p,m.ano()): continue
		var tipo: String=papel.get("preparo","natural")
		if not PREPAROS.has(tipo):tipo="natural"
		var para:=alvo(p,tipo)
		var estado:=prever(p,tipo)
		papel.retrato_papel=Figurino.ficticia(estado,m.ano())
		papel.idade_papel=Figurino.idade(p,m.ano())
		papel.ator_papel=id
		if tipo=="natural" and (not p.has("condicao") or not papel.has("retorno")):continue
		var retorno:=int(papel.get("retorno",40))
		if not RETORNOS.has(retorno):retorno=40
		var ate: int=m.semana+int(f.prazo.pre)
		p.preparacao={"filme":f.id,"inicio":m.semana,"ate":ate,"fim":ate+int(f.prazo.filmagem),"retorno":retorno,"origem":alvo(p,"natural"),"destino":para}
		m.trajetos.get_or_add("preparando",{})[id]=true
		m.mexe(id).get_or_add("transformacoes",[]).append({"ano":m.ano(),"obra":f.titulo,"preparo":tipo,"retorno":retorno,"peso":medidas(estado,m.ano()).y})

static func semana(m: Mundo) -> void:
	var artistas: Dictionary=m.trajetos.get("preparando",{})
	for id in artistas.keys():
		var p:=m.pessoa(id)
		var a: Dictionary=p.get("preparacao",{})
		if not a or p.get("morte",0):
			artistas.erase(id)
			continue
		if m.filmes.get(a.filme,{}).get("fase","")=="cancelado" and a.fim>m.semana:
			a.destino=alvo(p,"natural")
			a.ate=m.semana
			a.fim=m.semana
			a.retorno=40
		var k:=smoothstep(float(a.inicio),maxf(a.inicio+1,a.ate),m.semana)
		var semanas:=int(a.get("retorno",40))
		var relaxa:=0.0 if semanas==-1 else smoothstep(a.fim,a.fim+semanas,m.semana)
		var v: Dictionary=p.get_or_add("condicao",{})
		for dim in ["massa","forca"]: v[dim]=lerpf(a.origem[dim],a.destino[dim],k)*(1.0-relaxa)
		if relaxa>=1.0 or (semanas==-1 and m.semana>=a.fim):
			if relaxa>=1.0:p.erase("condicao")
			p.erase("preparacao")
			artistas.erase(id)
