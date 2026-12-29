extends RefCounted
## Ensaio reproduzível com intérpretes fictícios adultos e material do próprio jogo.
const Direcao:=preload("res://scripts/ferramentas/teste_direcao.gd")
const Negativo:=preload("res://scripts/sim/negativo.gd")
const ATOS:=[
	["A maré","Toda noite, a lagoa devolve uma lembrança.","Desta vez, ela voltou com a minha voz.","nudez",""],
	["O chamado","Lia vê uma luz atravessar o quarto.","Minha irmã usava aquela pulseira.","espirito","lumes"],
	["A visita","Há quinze anos a porta do farol não abre.","Eu deixei você entrar?","fantasma","chuva"],
	["A máscara","Do outro lado do vidro, alguém imita seus movimentos.","Ela nunca soube nadar.","aparece","tempestade"],
	["Estilhaços","O primeiro golpe vem de dentro do espelho.","Não olha para o corte.","sangue",""],
	["Uma fresta","O vidro pisca. A voz da irmã pede socorro.","Agora eu sei o que engoliu você.","gore",""],
	["O guardião","Lia chama o guardião que desenhava com a irmã.","Só precisamos de um segundo de luz.","heroi","cinzas"],
	["A passagem","Por um segundo o espelho vira água.","Solta a minha mão. Já chegamos.","portal","lumes"]]

static func amostra(m: Mundo, em_cartaz:bool)->Dictionary:
	var r:=Roteiro.criar(m,{"titulo":"Maré de Vidro","genero":"terror","genero2":"fantasia","temas":["sobrenatural"],"epoca":"atual","sexo":"F","loc":"poa","autor":Direcao._talento(m,"roteiro","F"),"lingua":"pt","publico":"18"})
	r.dur=103
	r.premissa="A lagoa devolve a voz de uma mulher desaparecida há quinze anos."
	r.cenas=Roteiro.cenas(m,r)
	m.roteiros.append(r)
	var f:=m.comprar_roteiro(r.id)
	m.batizar(f,0,"Lia")
	m.batizar(f,1,"Ari")
	Censura.definir(m,f,"sangue",3)
	for cargo in Producao.cargos(f):
		var id:=Direcao._talento(m,"ator" if cargo.begins_with("p") else cargo,Producao.contrato(f,cargo).get("sexo","F"))
		m.contratar(f,id,cargo,{"cache":0.01})
	f.papeis[0].preparo="potencia"
	f.papeis[0].figurino_manual="denim"
	for i in f.cenas.size():
		var h:Array=ATOS[i%ATOS.size()]
		f.cenas[i].nome=h[0]
		f.cenas[i].noite=true
		Roteiro.reescrever_cena(f,i,h[1],h[2],0)
	f.locais=["poa"]
	if not em_cartaz:return f
	m.sinal_verde(f)
	Direcao._avanca(m,f,"pos")
	for i in f.cenas.size():
		var h:Array=ATOS[i%ATOS.size()]
		var c:Dictionary=f.cenas[i]
		c.corte=true
		c.guardar=false
		Trucagem.anotar(m,f,i,{"tipo":h[3],"ar":h[4],"lado":[1,0,2,1,1,1,1,1][i%8]})
	var tr:=Trailer.montar(m,f,{"seg":30,"revela":2,"semente":919,"peca":"teaser"})
	var v: Array=[Trailer._corte("estudio",1.9,"abre"),Trailer._corte("cartela",2.25,"abre",{"txt":"HÁ QUINZE ANOS, ELA DESAPARECEU."})]
	for i in [1,2,3,4,5,6,7]:
		if i>=f.cenas.size():continue
		var fx:=Trucagem.cena(m,f,i)
		v.append(Trailer._corte("quadro",[0,3,3,2,1.4,1.45,3.4,2.3][i],"sobe" if i<4 else "climax",{"cena":i,"plano":"medio" if i!=3 else "geral","sem":919+i,"mov":"aprox","fx":fx}))
		if i==2:v.append(Trailer._corte("cartela",2.4,"vira",{"txt":"ESTA NOITE, A ÁGUA FALOU."}))
		if i==3:v.append(Trailer._corte("preto",0.52,"vira"))
	v.append(Trailer._corte("preto",0.88,"fim"))
	v.append(Trailer._corte("titulo",3.45,"fim",{"trans":"fade"}))
	v.append(Trailer._corte("data",2.05,"fim",{"txt":"EM BREVE NOS CINEMAS","trans":"fade"}))
	tr.cortes=v
	Trailer.avaliar(m,f,tr)
	f.trailer=tr
	return f

# Os testes de interface usam uma partida em memória e não substituem a gravação do jogador.
class EstudioProva extends Mundo:
	func salvar(_vaga := "auto") -> Error:
		return OK

class IlhaProva extends Tela:
	func _guardar() -> void: pass
	func refaz() -> void: pass

static func controles(m:Mundo,f:Dictionary,ok:Callable)->void:
	Ui.tema()
	var tela:=IlhaProva.new()
	var mundo:=EstudioProva.new()
	for campo in m._campos():mundo.set(campo,m.get(campo))
	tela.m=mundo
	var filme:=f.duplicate(true)
	var pain:=IlhaEfeitos.filme(tela,filme,1)
	for bot in pain.find_children("*","Button",true,false):
		if bot.text in ["Explosão","Direita","Intensa","Metade"]:bot.pressed.emit()
	for opt in pain.find_children("*","OptionButton",true,false):
		if opt.item_count==Trucagem.AR.size():opt.item_selected.emit(Trucagem.AR.keys().find("neve"))
	var e:=Trucagem.cena(mundo,filme,1)
	ok.call(e.tipo=="explosao" and e.lado==2 and e.forca==2 and e.entrada==2 and e.ar=="neve","botões da ilha gravam as escolhas de cena")
	pain.free()
	var tr:Dictionary=filme.trailer
	var k:int=tr.cortes.find_custom(func(x):return x.t=="quadro")
	var editor:=IlhaEfeitos.trailer(tela,filme,tr,k)
	var menus:=editor.find_children("*","OptionButton",true,false)
	for i in menus.size():
		menus[i].item_selected.emit([Trucagem.ELENCO.keys().find("portal"),Trucagem.AR.keys().find("chuva"),0,2,1][i])
	e=tr.cortes[k].fx
	ok.call(e.tipo=="portal" and e.lado==0 and e.forca==2 and e.entrada==1 and e.ar=="chuva","controles do trailer aplicam efeito e clima independentemente")
	editor.free()
	tela.free()

static func rodar(t:Variant)->void:
	var ok:Callable=t.ok
	var m:=Mundo.novo("Lagoa Filmes","medio",2027,"BR",919,2)
	var f:=amostra(m,true)
	ok.call(f.fase=="pos" and f.cenas.size()==8,"produção de oito cenas chega à ilha de edição")
	if f.fase!="pos":return
	controles(m,f,ok)
	var id:String=f.papeis[0].ator
	var p:=m.pessoa(id)
	var semente:=m.rng.state
	ok.call(Moda.disponiveis(2027).size()==32 and Moda.disponiveis(1950).is_empty(),"32 conjuntos e recorte histórico")
	for k in Moda.disponiveis(2027):
		var traje:String=k+"~3~bota"
		var ro:=Moda.modelo(traje)
		ok.call(Provador.guardar(m,id,traje) and m.roupa_de(p,m.ano())==traje and ro.pe=="bota" and ro.c1=="912c43",k+" admite ajuste de cor e calçado")
	ok.call(not Provador.guardar(m,id,"falso~99~bota") and m.rng.state==semente,"prova não mexe na simulação")
	var original:=m.roupa_de(p,m.ano())
	var papel:Dictionary=f.papeis[0]
	ok.call(papel.has("retrato_papel") and papel.retrato_papel.peso>p.peso and m.vivo(id).transformacoes.size()==1,"a preparação é registrada")
	var corte:=Negativo.copia(m,f)
	var xs:Array=corte.cortes.filter(func(x):return x.get("fx",{}).get("tipo","")!="")
	ok.call(xs.size()==8 and xs[0].fx.tipo=="nudez" and xs[5].fx.tipo=="gore","um efeito por cena sem repetir nas reações")
	var tr:=Trailer.montar(m,f,{"revela":2})
	ok.call(tr.cortes.all(func(c):return c.get("fx",{}).get("tipo","") not in Trucagem.ADULTOS),"trailer automático protege conteúdo adulto")
	var k:int=tr.cortes.find_custom(func(x):return x.t=="quadro")
	ok.call(Trucagem.trailer(m,f,tr,k,{"tipo":"raio"}) and tr.cortes[k].fx.tipo=="raio" and xs[0].fx.tipo=="nudez","anúncio editado à parte")
	tr.solto=0
	ok.call(not Trucagem.trailer(m,f,tr,k,{"tipo":"heroi"}),"não altera anúncio já publicado")
	ok.call(not Trucagem.anotar(m,f,78,{"tipo":"gore"}) and not Trucagem.anotar(m,f,1,{"tipo":"falso"}),"rejeita dados inválidos")
	ok.call(Negativo.guardar(f,"diretor") and Trucagem.anotar(m,f,0,{"tipo":"portal"}) and Negativo.restaurar(f,"diretor") and Trucagem.cena(m,f,0).tipo=="nudez","salvar e restaurar a edição recupera a escolha")
	m.bastidores.nivel=0
	ok.call(not Trucagem.anotar(m,f,0,{"tipo":"nudez"}) and not Trucagem.cena(m,f,5).tipo,"efeitos reservados ao modo adulto")
	m.bastidores.nivel=2
	ok.call(m.salvar("teste_mare12")==OK,"salva a transformação, o traje e os efeitos")
	var n:=Mundo.abrir("teste_mare12")
	var salvo:Dictionary=n.filmes[f.id]
	ok.call(n.roupa_de(n.pessoa(id),n.ano())==original and Trucagem.cena(n,salvo,2).tipo=="fantasma","figurino e cena resistem à recarga")
	var fixo:=hash(salvo.papeis[0].retrato_papel)
	for dur in [104,-1]:
		var ramo:=Mundo.abrir("teste_mare12")
		var ator:=ramo.pessoa(id)
		ator.preparacao.retorno=dur
		ramo.semana=ator.preparacao.fim+60
		Constituicao.semana(ramo)
		if dur==-1:
			ok.call(not ator.has("preparacao") and is_equal_approx(ator.condicao.massa,0.115),"o novo porte permanece sem prender o relógio semanal")
		else:
			ok.call(ator.condicao.massa>0.0 and ator.condicao.massa<0.115,"transição lenta ainda em andamento")
			ramo.semana+=45
			Constituicao.semana(ramo)
			ok.call(not ator.has("condicao"),"fim da transição de dois anos")
	n.semana+=90
	Constituicao.semana(n)
	ok.call(not n.pessoa(id).has("condicao") and hash(salvo.papeis[0].retrato_papel)==fixo,"o físico muda sem regravar o filme")
