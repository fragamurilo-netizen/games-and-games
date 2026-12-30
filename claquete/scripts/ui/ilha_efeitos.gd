class_name IlhaEfeitos
extends RefCounted
## A cópia do filme guarda efeitos por cena. O anúncio permite uma escolha independente por corte.
const ENTRADA := ["Início","Um pouco depois","Metade"]
const NOTAS := {"aparece":"A figura surge no fundo e avança de repente para a lente.","fantasma":"O vulto flutua no cenário. Deixe espaço de um dos lados da imagem.","espirito":"Uma luz viva sobe em espiral com um rastro de partículas.","sangue":"Respingos na lente, gotas e uma poça no chão.","gore":"18+   •   Plano de uma criatura com efeitos de ruptura e sangue.","heroi":"O Guardião do Arco decola, abre a capa e dispara uma carga elétrica.","portal":"Um anel de energia se abre no cenário.","explosao":"Bola de fogo com fumaça e estilhaços.","raio":"Uma descarga atravessa o céu e atinge o chão.","nudez":"18+   •   Banho ao luar com uma banhista adulta fictícia em ilustração de costas. Não usa a aparência do elenco."}

static func lista(d: Dictionary,atual: String,ao_escolher: Callable)->Control:
	var itens:=d.keys()
	return Ui.opcoes(d.values(),maxi(0,itens.find(atual)),func(i):ao_escolher.call(itens[i]))

static func escolha(rotulo: String,itens: Array,atual: int,fn: Callable)->Control:
	var v:=[]
	for i in itens.size():v.append([i,itens[i]])
	return Ui.linha([Ui.larg(Ui.rot(rotulo,15,Ui.CINZA),96),Ui.escolha(v,atual,fn,14,false)],7)

static func filme(t: Tela,f: Dictionary,k: int)->Control:
	var tr:Dictionary=Producao.Negativo.copia(t.m,f) if f.fase=="pos" else f.get("copia",{})
	var visible: Array=tr.get("cortes",[]).filter(func(x):return x.t=="quadro" and x.cena==k)
	if visible.is_empty():return Ui.rot("Selecione uma cena filmada que esteja no corte.",20,Ui.CINZA)
	var unico:Dictionary=tr.duplicate()
	var corte:Dictionary=visible[0].duplicate(true)
	corte.dur=3.8
	corte.trans="corte"
	corte.legenda=""
	corte.resposta=""
	unico.cortes=[corte]
	unico.capitulos=[]
	unico.prova_fx=true
	unico.seg=corte.dur
	var x:=TocaTrailer.novo(t.m,f,unico,{"parado":true})
	x.t=1.98
	x.custom_minimum_size=Vector2(520,318)
	var e: Dictionary=Trucagem.cena(t.m,f,k) if f.fase=="pos" else corte.get("fx",Trucagem.PALCO)
	var nome: String=f.cenas[k].nome
	var painel:=Ui.coluna([Ui.rot("EFEITOS ESPECIAIS    /    PLANO %02d" % (k+1),15,Ui.destaque,true),Ui.corta(Ui.tit(nome,34)),Ui.enche(x),Ui.rot(NOTAS.get(e.tipo,"Escolha uma intervenção ou trabalhe apenas com o clima."),15,Ui.CINZA,false,true)],9)
	if f.fase!="pos":return Ui.linha([Ui.enche(painel),Ui.rot("Cópia fechada. Os efeitos desta cena foram preservados.",16)],16)
	var alterar:=func(valor,campo):
		if campo=="tipo":
			var motivo:=Trucagem.impedimento(t.m,f,valor)
			if motivo:
				t.jogo.avisar(motivo)
				return
		e[campo]=valor
		if Trucagem.anotar(t.m,f,k,e):t._guardar()
	var box:=Ui.coluna([Ui.rot("Efeito da cena",17,Ui.TINTA,true)],10)
	var g:=Ui.grade(3,[],6)
	for tipo in Trucagem.elenco():
		var btn:=Ui.bot(Trucagem.ELENCO[tipo],alterar.bind(tipo,"tipo"))
		Ui.marca(btn,tipo==e.tipo)
		var motivo:=Trucagem.impedimento(t.m,f,tipo)
		btn.disabled=motivo!=""
		btn.tooltip_text=motivo if motivo else NOTAS.get(tipo,"Retirar o efeito.")
		g.add_child(Ui.cresce(btn))
	box.add_child(g)
	box.add_child(Ui.linha([Ui.larg(Ui.rot("Clima",15,Ui.CINZA),96),Ui.cresce(lista(Trucagem.AR,e.ar,alterar.bind("ar")))]))
	box.add_child(escolha("Posição",Trucagem.LADO,e.lado,alterar.bind("lado")))
	box.add_child(escolha("Intensidade",Trucagem.FORCA,e.forca,alterar.bind("forca")))
	box.add_child(escolha("Entrada",ENTRADA,e.entrada,alterar.bind("entrada")))
	box.add_child(Ui.bot("Restaurar sugestão",func():
		f.corte.get("efeitos",{}).erase(str(k))
		t._guardar()))
	var aviso:=Trucagem.impedimento(t.m,f,"gore")
	if Bastidores.niveis().size() > 2: box.add_child(Ui.rot(("Gore e nudez   ·   "+aviso if aviso else "Gore e nudez só entram quando escolhidos.")+" Na aba Trailer, defina o efeito de cada corte separadamente.",14,Ui.CINZA,false,true))
	return Ui.linha([Ui.enche(painel,1.15),Ui.enche(Tela.rola("efeitos",box))],24)

static func trailer(t: Tela,f: Dictionary,tr: Dictionary,i:int)->Control:
	var op:Dictionary=tr.cortes[i].get("fx",Trucagem.PALCO).duplicate()
	var definir:=func(v,k):
		if k=="tipo":
			var erro:=Trucagem.impedimento(t.m,f,v)
			if erro:
				t.jogo.avisar(erro)
				t.refaz()
				return
		op[k]=v
		if Trucagem.trailer(t.m,f,tr,i,op):SalaTrailer._mudou(t,f)
	var l:=Ui.linha([Ui.rot("Efeito",14,Ui.CINZA),Ui.cresce(lista(Trucagem.elenco(),op.tipo,definir.bind("tipo"))),Ui.rot("Clima",14,Ui.CINZA),Ui.cresce(lista(Trucagem.AR,op.ar,definir.bind("ar")))],8)
	var p:=Ui.linha([Ui.cresce(Ui.opcoes(Trucagem.LADO,op.lado,definir.bind("lado"))),Ui.cresce(Ui.opcoes(Trucagem.FORCA,op.forca,definir.bind("forca"))),Ui.cresce(Ui.opcoes(ENTRADA,op.entrada,definir.bind("entrada")))])
	return Ui.coluna([l,p],5)
