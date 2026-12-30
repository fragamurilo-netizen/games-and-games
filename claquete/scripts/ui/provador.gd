class_name Provador
extends RefCounted
## A prova é local à tela. Somente a confirmação altera a ficha da partida.
const OURO := Color("e5bb83")
const GRUPOS := {
	"Rua":["denim","varsity","aviao","moto","oversized","track","urban","workwear","marinheiro"],
	"Saias":["tenista","saia_midi","saia_lapis","cropped","tweed"],
	"Vestidos":["vestido_curto","vestido_midi","cetim","seda","metal"],
	"Shorts":["shorts","short_alfaiataria","bermuda","corrida"],
	"Ternos":["terno_moderno","terno_cruzado","terno_festa","costume","esporte_fino"],
	"Outros":["linho","canelado","colete_moderno","malha"]}
const POSES := {"parado":"Frente","relaxado":"Natural","uma_mao":"Editorial","cintura":"Cintura"}
const CORES := [Color("37313a"),Color("183a48"),Color("735041")]

static func guardar(m: Mundo, id: String, chave: String) -> bool:
	if not m.pessoa(id) or (chave and not Moda.aceita(chave,m.ano())): return false
	if chave: m.mexe(id).traje_pessoal=chave
	else: m.mexe(id).erase("traje_pessoal")
	return true

static func espelho(m: Mundo, p: Dictionary, roupa: String, pose: String, fundo: Color, nome: String, grande := true) -> Control:
	var figura := Regua.corpo(Figurino.ficha(p,m.ano()),p,m.ano(),roupa,pose,grande)
	var c := Control.new()
	c.custom_minimum_size=Vector2(200,350) if grande else Vector2(120,160)
	c.clip_contents=true
	c.mouse_filter=Control.MOUSE_FILTER_IGNORE
	figura.changed.connect(c.queue_redraw)
	c.draw.connect(func():
		var w:=c.size.x
		var h:=c.size.y
		var centro:=Vector2(w*0.5,h*0.41)
		var base:=h-43 if grande else h-26
		c.draw_rect(Rect2(Vector2.ZERO,c.size),fundo.darkened(0.54))
		for i in 38:
			var t:=i/37.0
			c.draw_circle(centro,h*(0.87-0.754*t),fundo.darkened(0.36).lerp(fundo.lightened(0.28),t))
		c.draw_rect(Rect2(0,base-h*0.078,w,h*0.078+43),fundo.darkened(0.36))
		for i in 11:
			var x: float = w*i/10.0
			c.draw_line(Vector2(x,base-h*0.078),Vector2(x+(x-w/2)*0.35,h),Color(1,1,1,0.055),1)
		if grande:
			for x in [17.0,w-17.0]:
				c.draw_line(Vector2(x,0),Vector2(x,h),Color("1a1920"),21)
				for i in 12:
					var pos:=Vector2(x,(h-36)*((i+0.5)/12.0))
					for j in 7: c.draw_circle(pos,5.6+j*1.48,Color(1,0.72,0.41,0.052))
					c.draw_circle(pos,5.4,Color("fff1cb"))
		var k:=minf((base-28.0)/float(p.altura),w/(98.0 if grande else 83.0))
		c.draw_set_transform(Vector2(centro.x,base),0,Vector2(1,0.116))
		for i in 18: c.draw_circle(Vector2.ZERO,(33-i*1.41)*k,Color(0,0,0,0.075))
		c.draw_set_transform(Vector2.ZERO)
		c.draw_texture_rect(figura,Rect2(centro.x-60*k,base-230*k,120*k,230*k),false)
		c.draw_rect(Rect2(0,h-(32 if grande else 22),w,32 if grande else 22),Color("14151c"))
		c.draw_string(Ui.forte, Vector2(6,h-(10 if grande else 6)),Fala.t(nome),HORIZONTAL_ALIGNMENT_CENTER,w-12,15 if grande else 12,OURO))
	return c

static func monta(t: Tela,id: String) -> Control:
	var m:=t.m
	var p:=m.pessoa(id)
	var atual:=m.roupa_de(p,m.ano())
	var op: Dictionary=t.est.get("vestir",{})
	if op.get("id","")!=id or not Moda.aceita(op.get("modelo",""),m.ano()):
		var a:=atual.split("~")
		var modelo:=a[0] if Moda.aceita(atual,m.ano()) else "denim"
		op={"id":id,"modelo":modelo,"pal":int(a[1]) if a.size()==3 else 0,"pe":a[2] if a.size()==3 else "auto","pose":"parado","luz":1}
		t.est.vestir=op
	var grupo: String=GRUPOS.keys().filter(func(k):return op.modelo in GRUPOS[k])[0]
	var chave: String=op.modelo+"~"+str(op.pal)+"~"+op.pe
	var ro:=Moda.modelo(chave)
	var troca:=func(k,v): op[k]=v; t.refaz()
	var lateral := Ui.coluna([Ui.rot("FIGURINO    /    %d" % m.ano(),15,OURO,true),Ui.corta(Ui.tit(p.nome,38)),Ui.rot("Coleção",17,Ui.CINZA,true)],10)
	var tipos:=Ui.grade(2,[],6)
	for g in GRUPOS:
		var itens: Array=GRUPOS[g].filter(func(k):return Moda.aceita(k,m.ano()))
		if not itens: continue
		var bot:=Ui.bot(g,troca.bind("modelo",itens[0]))
		Ui.marca(bot,g==grupo)
		tipos.add_child(Ui.cresce(bot))
	lateral.add_child(tipos)
	var modelos:=Ui.coluna([],6)
	for k in GRUPOS[grupo]:
		if not Moda.aceita(k,m.ano()):continue
		var estilo:=Moda.modelo(k)
		var faixa:=Ui.linha([],3)
		for cor in [estilo.c1,estilo.c2,estilo.c3]:
			var amostra:=ColorRect.new()
			amostra.color=Color(cor)
			amostra.custom_minimum_size=Vector2(13,27)
			faixa.add_child(amostra)
		modelos.add_child(Ui.clicavel(Ui.linha([faixa,Ui.rot(estilo.nome,16,Ui.TINTA,true)],13),troca.bind("modelo",k),k==op.modelo,10,Ui.PAINEL))
	lateral.add_child(Ui.enche(Tela.rola("modelos_"+grupo,modelos)))
	var fisico:=Constituicao.medidas(p,m.ano())
	var palco:=espelho(m,p,chave,op.pose,CORES[op.luz],"%s     /     %d cm    ·    %d kg" % [ro.nome,fisico.x,fisico.y])
	var lateral2:=Ui.coluna([Ui.rot("PROVA DE FIGURINO",15,OURO,true),Ui.tit(ro.nome,38),Ui.rot(ro.desc,16,Ui.CINZA,false,true),Ui.rot("Combinação de cores",16,Ui.TINTA,true)],9)
	var amostras:=Ui.grade(2,[],6)
	for i in Moda.PALETAS.size():
		var item:=Moda.modelo(op.modelo+"~"+str(i)+"~auto")
		var c:=ColorRect.new()
		c.custom_minimum_size=Vector2(23,24)
		c.color=Color(item.c1)
		amostras.add_child(Ui.cresce(Ui.clicavel(Ui.linha([c,Ui.rot(Moda.PALETAS[i][0],15)],7),troca.bind("pal",i),op.pal==i,9,Ui.PAINEL)))
	lateral2.add_child(amostras)
	lateral2.add_child(Ui.rot("Calçado",16,Ui.TINTA,true))
	var calc:=Moda.PES.values()
	calc[0]="Do conjunto · "+Moda.PES[Corpo.ROUPAS[op.modelo].pe]
	lateral2.add_child(Ui.opcoes(calc,Moda.PES.keys().find(op.pe),func(i):troca.call("pe",Moda.PES.keys()[i])))
	lateral2.add_child(Ui.rot("Pose",16,Ui.TINTA,true))
	lateral2.add_child(Ui.escolha(POSES.keys().map(func(k):return [k,POSES[k]]),op.pose,func(x):troca.call("pose",x),14,true))
	lateral2.add_child(Ui.rot("Fundo",16,Ui.TINTA,true))
	lateral2.add_child(Ui.escolha([[0,"Ameixa"],[1,"Petróleo"],[2,"Cobre"]],op.luz,func(x):troca.call("luz",x)))
	lateral2.add_child(Ui.rot("O conjunto fica na ficha ilustrada. Cada papel conserva o figurino da produção.",15,Ui.CINZA,false,true))
	var salvar:=func(x):
		if guardar(m,id,x):
			m.salvar()
			t.est.erase("vestir")
			t.est.ficha="retrato"
			t.jogo.atualizar()
	var botoes:=Ui.linha([Ui.cresce(Ui.bot("Usar o original",salvar.bind(""))),Ui.cresce(Ui.bot("Vestir e guardar",salvar.bind(chave),true))])
	var final:=Ui.coluna([Ui.enche(Tela.rola("ajustes_roupa",lateral2)),botoes],14)
	return Ui.linha([Ui.larg(lateral,346),Ui.enche(palco),Ui.larg(final,405)],26)


static func papel(t: Tela, f: Dictionary) -> Control:
	var m:=t.m
	var ids: Array=[]
	for k in f.papeis.size():
		var id: String=f.papeis[k].ator
		if id and Constituicao.elegivel(m.pessoa(id),m.ano()): ids.append(k)
	if not ids: return Tela.vazio("Preparação de elenco","Escale um intérprete adulto fictício ou assuma um papel para testar as transformações.",Ui.bot("Equipe e elenco",func():t.muda("aba","equipe")))
	var k:int=t.est.get("artista",ids[0])
	if k not in ids:k=ids[0]
	var pp:Dictionary=f.papeis[k]
	var p:=m.pessoa(pp.ator)
	var tipo:String=pp.get("preparo","natural")
	var depois:=Constituicao.prever(p,tipo)
	var vestir:=m.roupa_de(p,m.ano())
	var antes:=Constituicao.medidas(p,m.ano())
	var fim:=Constituicao.medidas(depois,m.ano())
	var col:=Ui.coluna([Ui.rot("DIREÇÃO DE ELENCO",15,OURO,true),Ui.tit("Preparação",39)],10)
	var lista:=Ui.opcoes(ids.map(func(i):return m.pessoa(f.papeis[i].ator).nome+"  ·  "+str(f.papeis[i].nome)),ids.find(k),func(i):t.muda("artista",ids[i]))
	lista.fit_to_longest_item=false
	col.add_child(lista)
	col.add_child(Ui.rot("A mudança começa no sinal verde e avança durante a pré-produção. O filme guarda a aparência do papel.",15,Ui.CINZA,false,true))
	var op:=Ui.grade(2,[],7)
	for key in Constituicao.PREPAROS:
		var bt:=Ui.bot(Constituicao.PREPAROS[key][0],func():
			pp.preparo=key
			m.salvar()
			t.refaz())
		Ui.marca(bt,tipo==key)
		op.add_child(Ui.cresce(bt))
	col.add_child(op)
	if tipo!="natural" or p.get("condicao",{}):
		col.add_child(Ui.rot("Depois das filmagens",16,Ui.TINTA,true))
		var prazos:=Constituicao.RETORNOS.keys()
		var retorno:=int(pp.get("retorno",-1 if tipo=="natural" and not p.has("preparacao") else 40))
		var voltar:=Ui.opcoes(Constituicao.RETORNOS.values(),maxi(0,prazos.find(retorno)),func(i):
			pp.retorno=prazos[i]
			m.salvar())
		col.add_child(voltar)
	col.add_child(Ui.rot("Figurino do papel",16,Ui.TINTA,true))
	var vest: Array=[""]
	if f.epoca=="atual": vest+=Moda.disponiveis(m.ano())
	var escolhido:String=pp.get("figurino_manual","")
	if escolhido not in vest: escolhido=""
	var escolha:=Ui.opcoes(vest.map(func(x):return "Da direção de arte" if x=="" else Moda.nome(x)),vest.find(escolhido),func(i):
		pp.figurino_manual=vest[i]
		m.salvar()
		t.refaz())
	col.add_child(escolha)
	if vest.size()==1: col.add_child(Ui.rot("O guarda-roupa respeita a época deste roteiro.",14,Ui.CINZA,false,true))
	var historia: Array=m.vivo(p.id).get("transformacoes",[])
	if historia:
		col.add_child(Ui.rot("Últimos papéis",16,OURO,true))
		for x in historia.slice(-3):
			col.add_child(Ui.rot("%d    %s  ·  %s" % [x.ano,x.obra,Constituicao.PREPAROS[x.preparo][0]],14,Ui.TINTA,false,true))
	var traje:String=escolhido if escolhido else vestir
	return Ui.linha([Ui.larg(Tela.rola("preparo",col),357),Ui.enche(espelho(m,p,vestir,"parado",CORES[0],"Hoje   /   %d kg" % antes.y)),Ui.enche(espelho(m,depois,traje,"parado",CORES[1],"No papel   /   %d kg" % fim.y))],18)
