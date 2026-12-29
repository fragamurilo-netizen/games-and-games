class_name EfeitosCena
extends RefCounted
## Camadas ópticas do negativo. Coordenadas em uma janela de 500 unidades de altura.
## Uma pose depende só do tempo local da cena. Buscar, pausar e rever preserva as partículas.
var no:Control
var luz:Texture2D
var w:float
var z:float
var s:float
var u:float
var pos:float
var nivel:float
var baixa:bool
var sem:int

static func projetar(tela:Control, tamanho:Vector2, op:Dictionary, tempo:float, fracao:float, semente:int, reduz:bool, disco:Texture2D)->void:
	if not op or tamanho.y<1:return
	var a:=EfeitosCena.new()
	a.no=tela
	a.luz=disco
	a.z=tamanho.y/500.0
	a.w=tamanho.x/a.z
	a.pos=a.w*(0.24+0.26*int(op.lado))
	a.nivel=0.74+0.26*int(op.forca)
	a.sem=absi(semente)%1831
	a.baixa=reduz
	var inicio:=0.21*int(op.entrada)
	a.u=0.58 if reduz else clampf((fracao-inicio)/(1.0-inicio),0.0,1.0)
	a.s=1.37 if reduz else tempo
	a.origem()
	if a.u>0:
		match op.tipo:
			"aparece","fantasma":a.fantasma(op.tipo=="aparece")
			"espirito":a.espirito()
			"heroi":a.heroi()
			"sangue":a.sangue()
			"gore":a.criatura()
			"nudez":a.lagoa()
			"portal":a.portal()
			"explosao":a.explosao()
			"raio":a.raio()
	a.origem()
	a.clima(op.ar)
	tela.draw_set_transform(Vector2.ZERO)

func origem(p:=Vector2.ZERO,esc:=1.0,giro:=0.0)->void:
	no.draw_set_transform(p*z,giro,Vector2.ONE*z*esc)

func sorte(i:int)->float:
	return fposmod(sin(float(i+sem)*78.233)*43758.5453,1.0)

func brilho(p:Vector2,rx:float,ry:float,cor:Color)->void:
	no.draw_texture_rect(luz,Rect2(p-Vector2(rx,ry),Vector2(rx*2,ry*2)),false,cor)

func elipse(p:Vector2,x:float,y:float,cor:Color,n:=32)->void:
	# A reflexão começa com altura nula. Evita polígonos subpixel no primeiro quadro.
	if minf(absf(x),absf(y))<0.18 or cor.a<=0.001:return
	var a:=PackedVector2Array()
	for i in n:a.append(p+Vector2.from_angle(TAU*i/n)*Vector2(x,y))
	no.draw_colored_polygon(a,cor)

func pol(val:Array,cor:Color)->void:
	var v:=PackedVector2Array()
	for i in range(0,val.size(),2):v.append(Vector2(val[i],val[i+1]))
	no.draw_colored_polygon(v,cor)

func linha(x:Vector2,y:Vector2,c:Color,t:float)->void:
	no.draw_line(x,y,c,t,true)
	no.draw_circle(x,t*0.5,c)
	no.draw_circle(y,t*0.5,c)

func tom(cor:String,a:float)->Color:return Color(Color(cor),clampf(a,0,1))

func tela(cor:Color)->void:no.draw_rect(Rect2(0,0,w,500),cor)

func clima(modo:String)->void:
	if not modo:return
	var chuva:=modo in ["chuva","tempestade"]
	if chuva:tela(Color(0.025,0.089,0.177,0.23))
	if modo=="tempestade" and not baixa:
		var fo:=smoothstep(0.08,0.31,u)*(1-smoothstep(0.31,0.58,u))
		brilho(Vector2(w*0.19,0),w*0.85,760,Color(0.6,0.75,1,fo*0.56))
	for i in int((132 if chuva else 62)*nivel):
		var k:=sorte(i+17)
		var yy:=fposmod(sorte(i+31)*620.0+s*(650+k*450 if chuva else (52+k*35 if modo=="neve" else -24-k*64)),620.0)-50
		var xx:=fposmod(w*sorte(i*5)+(-0.25*yy if chuva else (42*sin(s*1.44+i)+s*19)),w)
		var p:=Vector2(xx,yy)
		if chuva:no.draw_line(p,p+Vector2(-6,24)*(0.55+k),Color(0.75,0.89,0.97,0.078+0.24*k),0.6+k,true)
		elif modo=="neve": no.draw_circle(p,k*2.86+0.53,Color(0.92,0.96,1,0.21+0.64*k))
		else:
			var cor:=Color("ffc873") if modo=="lumes" else Color("ff5932")
			var r:=1.1+0.61*sin(3.6*s+i)+k
			brilho(p,r*5,r*5,Color(cor,0.34))
			no.draw_circle(p,r,cor.lightened(k*0.4))

func fantasma(susto:bool)->void:
	var a:=smoothstep(0.04,0.38,u)*(1-smoothstep(0.79,1.0,u))
	if susto:a=smoothstep(0.23,0.288,u)*(1-smoothstep(0.74,0.91,u))
	if a<0.008:return
	var fac:=0.9+0.095*nivel
	if susto:fac+=1.98*smoothstep(0.27,0.55,u)
	var x:=lerpf(pos,w*0.5,0.68*smoothstep(0.24,0.55,u) if susto else 0)+sin(s*1.83)*12
	var y:float=128+sin(2.7*s)*9+54*(1-a)+(55*smoothstep(0.27,0.55,u) if susto else 0)
	tela(tom("071222",0.32*a))
	brilho(Vector2(x,y+66),270*fac,340*fac,tom("85ddd4",0.34*a))
	origem(Vector2(x,y),fac)
	var cor:=Color("c1f5e6") if not susto else Color("192332")
	var preta:=Color("08141f")
	var fase:=s*2.2
	for i in 54:
		var l:float=i/53.0*2-1
		var v:=PackedVector2Array()
		for j in 13:
			var f:=j/12.0
			v.append(Vector2(l*(44+21*sin(PI*f*0.94)+39*f*f)+14*f*sin(i*0.16+fase+f*3.3),33+f*(298+28*sin(4*l+fase)+24*sorte(i))))
		no.draw_polyline(v,Color(cor.lerp(preta,sorte(i)*0.78),a*(0.25+0.36*sorte(i+71))),4.3,true)
	for l in [-1.0,1.0]:
		var o:=Vector2(l*43,49)
		var b:=Vector2(l*78,114+16*cos(fase))
		var p:=Vector2(l*(82+13*cos(fase)),162-71*smoothstep(0.15,0.59,u)+18*sin(fase))
		linha(o,b,Color(cor,a*0.64),26)
		linha(b,p,Color(cor,a*0.55),14)
		elipse(p,8,12,Color(cor,a*0.83))
		for i in 5:
			var d:=(i-2.0)*3.2
			var dedo:=p+Vector2(d,0)
			linha(dedo,dedo+Vector2(1.68*d,-(16+7*sin(i*0.82))),Color(cor,a*0.88),2.5)
	origem(Vector2(x,y),fac,0.14*sin(s*1.6)-0.08)
	elipse(Vector2.ZERO,43,58,Color(preta,a))
	for i in 29:
		var d:=i/28.0*2-1
		var o:=Vector2(d*37,-52+26*d*d)
		var p:=Vector2(d*49+6*sin(fase),64+sorte(i)*88)
		linha(o,p,Color(Color("14222a").lerp(Color("496365"),sorte(i)*0.7),a*0.78),4.2)
	elipse(Vector2.ZERO,30,43,tom("a7c5b7",a*0.91))
	elipse(Vector2(6,1),23,43,tom("355058",a*0.48))
	for l in [-1.0,1.0]:
		var p:=Vector2(l*13,-6)
		elipse(p,9.3,6.37,Color(preta,a))
		linha(p,p+Vector2(l*3,16.6),Color(preta,a*0.48),2)
		no.draw_circle(p,1.91,tom("d7fff1",a))
	elipse(Vector2(0,21),6.5,5+11*smoothstep(0.23,0.6,u),Color(preta,a))
	for i in 7:
		var d:=(i-3)*5.1
		linha(Vector2(d,-41),Vector2(d*1.5,-9+12*sin(i)),Color(preta,a*0.69),2.6)

func espirito()->void:
	var a:=sin(u*PI)
	if a<=0:return
	tela(tom("062340",a*0.29))
	var centro:=Vector2(pos+78*sin(TAU*u-1.2),428-386*u)
	brilho(centro,260,260,tom("4aefff",a*0.48))
	for i in 14:
		var curva:=PackedVector2Array()
		for j in 32:
			var t:=j/31.0
			var h:=u-t*0.45
			curva.append(Vector2(pos+78*sin(TAU*h-1.2)+t*62*sin(6*h+s+i*0.21),428-386*h+18*t*cos(s+i)))
		no.draw_polyline(curva,tom("88fff4",a*(0.08+sorte(i)*0.38)),1.0+2.1*sorte(i),true)
	for i in 72:
		var r:=sorte(i)*108
		var p:=centro+Vector2.from_angle(4*i+s)*Vector2(r,r*0.56)+Vector2(0,35*sorte(i))
		no.draw_circle(p,0.7+1.4*sorte(i+93),tom("c1fff5",a*0.87))
	brilho(centro,60,77,tom("9efcff",a))
	elipse(centro,10+6*sin(2*s),19,tom("edfefa",a))

func portal()->void:
	var a:=smoothstep(0,0.28,u)*(1-smoothstep(0.78,1,u))
	if a<=0.01:return
	tela(tom("090828",0.23*a))
	origem(Vector2(pos,232),a*(0.9+0.1*nivel))
	brilho(Vector2.ZERO,320,350,Color("6936b48d"))
	elipse(Vector2.ZERO,116,187,Color("100d29f1"))
	for j in 3:
		var pts:=PackedVector2Array()
		for i in 95:
			var ang:=i*TAU/94
			pts.append(Vector2.from_angle(ang)*Vector2(117,190)*(1+0.041*sin(6*ang+4*s+j*1.94)))
		no.draw_polyline(pts,Color("7cecff") if j==0 else Color("d38df3"),2.5,true)
	for i in 119:
		var rad:=fposmod(s*0.47+sorte(i),1.0)
		var p:=Vector2.from_angle(i*4+s)*Vector2(117,190)*rad
		no.draw_circle(p,1.8*rad+0.2,Color(0.5+0.5*rad,0.93,1,rad))
		var o:=p*(1.0+0.61*rad)
		no.draw_line(o,o+o.orthogonal().normalized()*11,tom("d1a1f2",rad*0.52),1,true)

func electrica(uno:Vector2,dos:Vector2,energia:float)->void:
	var trazo:=PackedVector2Array([uno])
	for i in range(1,16):
		var f:=i/16.0
		trazo.append(uno.lerp(dos,f)+(uno-dos).orthogonal().normalized()*sin(PI*f)*sin(s*19+i*7.93)*25)
	trazo.append(dos)
	for v in [23,10,5,2]:
		no.draw_polyline(trazo,tom("ebfffc" if v==2 else "5dd7fd",energia*2.16/v),v,true)
	brilho(dos,141,93,tom("54cbff",energia*0.85))

func raio()->void:
	var g:=smoothstep(0.12,0.26,u)*(1-smoothstep(0.51,0.85,u))
	if g<=0:return
	var o:=Vector2(pos,374)
	tela(tom("4d9cd0",g*0.19))
	electrica(Vector2(pos-110,-20),o,g)
	electrica(Vector2(pos-72,126),o+Vector2(91,-43),g*0.56)
	brilho(o,52,55,tom("d3ffff",g))

func explosao()->void:
	var a:=smoothstep(0.08,0.26,u)
	if a<=0.01:return
	var p:=Vector2(pos,353)
	var r:=nivel*(a+0.3*u)
	brilho(p,470*r,400*r,tom("ff7f24",a*(1-u)))
	for i in 38:
		var f:=sorte(i)
		var o:=p+Vector2(cos(i*3.5)*165*f,-198*f-161*u)*r
		elipse(o,r*(40+41*f),r*(39+66*sorte(i+2)),Color(Color("493738").lerp(Color("190f20"),f),0.66*(1-smoothstep(0.75,1,u))))
	for i in 31:
		var f:=sorte(i)
		var o:=p+Vector2(cos(i*6.88)*144*f,-143*f-75*u)*r
		brilho(o,75*r,101*r,tom("ff4922",1-u))
		brilho(o,52*r,75*r,tom("ffcd56",1-u))
	brilho(p,178*r,155*r,tom("fff5b7",a*(1-u)))
	for i in 63:
		var vel:=Vector2.from_angle(PI+PI*sorte(i))*(184+611*sorte(i+11))*nivel
		var alvo:=p+vel*u+Vector2(0,258*u*u)
		no.draw_line(alvo,alvo-vel*0.037,tom("ffa22d",1-u),1.8,true)


## Personagem original. A capa tem bordas independentes e acompanha o impulso.
func heroi()->void:
	var t:=smoothstep(0,0.39,u)
	var sai:=smoothstep(0.76,1.0,u)
	var x:=lerpf(pos-274,pos,t)+sai*380
	var y:=lerpf(660,220,t)-sai*650+sin(5*s)*7
	var centro:=Vector2(x,y)
	var ganho:=smoothstep(0.25,0.56,u)*(1-smoothstep(0.74,0.96,u))
	tela(tom("072239",ganho*0.25))
	brilho(centro,320,365,tom("10bfb4",0.46))
	origem(centro,0.9+0.135*nivel,0.28*(1-t+sai))
	var gelo:=Color("50fce8")
	var tecido:=Color("15344c")
	var sombra:=Color("071727")
	var ouro:=Color("ffac4b")
	var detalhe:=Color("b04d2e")
	# Uma única malha para a capa, inclusive nas dobras vistas de perfil.
	var idx:=PackedInt32Array()
	var vertices:=PackedVector2Array()
	var cores:=PackedColorArray()
	for i in 22:
		var a:=i/22.0
		var b:=(i+1.13)/22.0
		var o:=Vector2(-42+86*a,-72)
		var p:=Vector2(-42+86*b,-72)
		for k in range(1,15):
			var h:=k/14.0
			var v:=Vector2(-42+86*a-205*h*h+65*h*a+26*h*sin(7*h+4*s),-72+h*(213+102*a)+18*h*sin(a*14+s*5))
			var q:=Vector2(-42+86*b-205*h*h+65*h*b+26*h*sin(7*h+4*s),-72+h*(213+102*b)+18*h*sin(b*14+s*5))
			var cor:=Color("751d29").lerp(Color("ff7736"),0.43+0.37*sin(i*0.79+2*h+3*s))
			var base:=vertices.size()
			vertices.append_array(PackedVector2Array([o,p,q,v]))
			idx.append_array(PackedInt32Array([base,base+1,base+2,base,base+3,base+2]))
			cores.append_array(PackedColorArray([cor,cor,cor,cor]))
			o=v
			p=q
	RenderingServer.canvas_item_add_triangle_array(no.get_canvas_item(),idx,vertices,cores)
	for l in [-1.0,1.0]:
		var frente:bool=l>0
		var quadril:=Vector2(l*14,37)
		var joelho:=Vector2(l*31,116) if not frente else Vector2(54,88+14*sin(3*s))
		var sola:=Vector2(-51,219) if not frente else Vector2(21,166)
		linha(quadril,joelho,sombra,43)
		linha(quadril+Vector2(4,0),joelho,tecido,31)
		linha(joelho,sola,sombra,26)
		linha(joelho,joelho.lerp(sola,0.73),Color("235a69"),30)
		linha(joelho-Vector2(0,6),joelho.lerp(sola,0.27),ouro,19)
		linha(sola,sola+Vector2(16,7),sombra,19)
		var ombro:=Vector2(l*44,-54)
		var cotovelo:=Vector2(-72,4+8*sin(4*s)) if not frente else Vector2(85,-33-37*ganho)
		var mao:=Vector2(-104,40) if not frente else Vector2(102+52*ganho,-73-27*ganho)
		linha(ombro,cotovelo,sombra,37)
		linha(ombro,cotovelo,tecido,29)
		linha(cotovelo,mao,sombra,27)
		linha(cotovelo.lerp(mao,0.14),cotovelo.lerp(mao,0.72),detalhe,29)
		linha(cotovelo.lerp(mao,0.25),cotovelo.lerp(mao,0.42),ouro,29)
		no.draw_circle(mao,14,tecido)
		if frente:
			brilho(mao,72,72,Color(gelo,ganho))
			if ganho>0.25:electrica(mao,mao+Vector2(490,-102),ganho)
	pol([-23,-78,-56,-64,-47,-29,-27,24,-24,45,23,45,32,9,49,-27,54,-63,23,-78],tecido)
	pol([-49,-60,0,-29,50,-59,33,-15,0,8,-28,-13],Color("156674"))
	pol([-52,-67,-28,-62,1,-27,30,-62,52,-67,4,-10],ouro)
	pol([-26,19,0,27,28,19,26,30,0,37,-25,30],ouro)
	pol([0,-46,14,-28,0,-6,-14,-28],gelo)
	brilho(Vector2(0,-28),57,57,Color(gelo,0.27+0.32*ganho))
	linha(Vector2(0,-79),Vector2(0,-65),sombra,29)
	elipse(Vector2(3,-100),26,33,sombra)
	pol([-23,-111,-17,-126,3,-136,24,-129,30,-108,18,-79,6,-70,-14,-81],Color("206070"))
	pol([-22,-110,5,-100,30,-111,22,-96,5,-89,-17,-94],sombra)
	pol([-18,-124,4,-133,27,-121,6,-105],ouro)
	pol([-15,-105,1,-100,-3,-96,-13,-98],gelo)
	pol([10,-100,25,-105,21,-97,11,-96],gelo)
	pol([-12,-90,6,-82,21,-91,13,-76,5,-72,-6,-81],Color("112336"))

func respingos(centro:Vector2,volume:float)->void:
	var t:=maxf(0.0,u-0.12)
	if t<=0:return
	for i in int(108*nivel):
		var ang:=PI*(0.89+1.27*sorte(i))
		var v:=Vector2.from_angle(ang)*(81+841*sorte(i+205))*volume
		var p:=centro+v*t+Vector2(0,592*t*t)
		var r:=sorte(i+56)*5.6+0.62
		var cor:=Color("650924").lerp(Color("da2031"),sorte(i+685))
		var cauda:=(v+Vector2(0,1184*t))*0.021
		linha(p-cauda,p,cor,r)
		no.draw_circle(p,r*0.37,tom("ff8871",0.6))
	for i in int(21*nivel):
		var t0:=sorte(i+44)*0.32
		if t<t0:continue
		var p:=centro+Vector2((sorte(i*7)-0.5)*w*0.88,(sorte(i+8)-0.64)*431)
		var r:=1+11*pow(sorte(i),2.9)
		elipse(p,r*1.24,r,tom("690820",0.88),14)
		var fim:=p+Vector2(r*0.1,r*16.5*(t-t0)*(t-t0))
		linha(p,fim,tom("880d1c",0.85),r*0.61)
		elipse(fim,r*0.49,r*0.72,Color("870719"),14)

func sangue()->void:
	respingos(Vector2(pos,302),nivel)
	if u>0.17:
		var r:=smoothstep(0.16,1,u)
		elipse(Vector2(pos,464),150*r,15*r,tom("620519",0.83))
		elipse(Vector2(pos-38*r,460),45*r,2*r,tom("eb4138",0.61))

## Insert integral de efeitos práticos. A criatura não depende do elenco ou da maquiagem de um artista.
func criatura()->void:
	var a:=smoothstep(0.11,0.46,u)
	var x:=pos+(w*0.5-pos)*0.68
	tela(Color("160f1d"))
	brilho(Vector2(x,243),w*0.72,480,tom("aa2739",0.72))
	origem(Vector2(x,238),0.89+u*0.17)
	for i in range(23,-1,-1):
		var d:=Vector2.from_angle(i*TAU/24)
		var o:=d*Vector2(247,175)
		var v:=o+Vector2.from_angle(i*TAU/24+sin(i+s)*0.31)*Vector2(115,89)
		linha(o,v,Color("3a1020"),30)
		linha(o,v,Color("791126"),12)
	elipse(Vector2.ZERO,290,207,Color("260c1c"))
	elipse(Vector2.ZERO,229,164,Color("480b1c"))
	for i in 24:
		var d:=Vector2.from_angle(TAU*i/24)
		var p:=Vector2(d.x*(90+113*a),d.y*(62+86*a))
		brilho(p,91,91,tom("bd1f26",0.5))
		var cor:=Color("711129").lerp(Color("d84046"),sorte(i+82))
		elipse(p,33+9*sin(s+i),29+12*cos(i),cor)
		elipse(p-Vector2(7,14),13,3,tom("ffb199",0.45))
	for i in 16:
		var d:=Vector2.from_angle(TAU*i/16)
		var p:=d*Vector2(164+68*a,108+58*a)
		var comp:=86+17*sin(i*5.1+s)
		var per:=d.orthogonal()*17
		no.draw_colored_polygon(PackedVector2Array([p-per,p+per,p-d*comp]),Color("dba47a"))
		linha(p,p-d*(comp*0.69),Color("ffe1b6"),7)
	var iris:=Vector2(sin(5*s)*21,cos(4*s)*12)
	elipse(iris,84,65,Color("e2976a"))
	elipse(iris,52,58,Color("d24b1e"))
	elipse(iris,17+4*sin(4*s),56,Color("2b061c"))
	elipse(iris-Vector2(22,23),12,9,tom("fffbd4",0.91))
	for l in [-1.0,1.0]:
		var y:float=l*(102+a*92)
		elipse(Vector2(0,y),244,109,Color("521229"))
		for i in 16:
			var dx:float=-201+i*26.8
			var o:=Vector2(dx,y-l*(85-absf(dx)*0.18+8*sin(i*3+s*3)))
			linha(o,o+Vector2(3,l*35),Color("9d2633"),13)
			linha(o-Vector2(3,0),o+Vector2(-2,l*18),Color("d24d46"),3)
	for i in 12:
		var x0:float=-161+sorte(i)*322
		var y:=28+86*a-16*sin(i)
		var medio:=Vector2(x0+sin(s*6+i)*16,0)
		var hilo:=tom("f88877",0.67)
		if u<0.26+sorte(i)*0.53:
			linha(Vector2(x0,-y),medio,hilo,3.5)
			linha(medio,Vector2(x0+25,y),hilo,2.3)
		else:linha(Vector2(x0,-y),Vector2(x0+6,-y+36),Color("ab0b1a"),6)
	origem()
	respingos(Vector2(x,255),nivel*1.24)

## Banho de lua. Ilustração de costas de uma personagem adulta fictícia sem referência fotográfica.
func lagoa()->void:
	tela(Color("15213d"))
	var x:=pos+sin(3*u)*15
	var moon:=w*0.5+(w*0.5-pos)*0.65+101
	brilho(Vector2(moon,134),370,361,tom("e6bdb1",0.6))
	no.draw_circle(Vector2(moon,134),72,Color("f7e3c3"),true,-1,true)
	for i in 4:
		var pts:=PackedVector2Array([Vector2(-2,305)])
		for j in 80:
			pts.append(Vector2(j*(w+4)/79.0-2,195+i*20+17*sin(j*0.26+i)+11*sin(0.56*j+i*4)))
		pts.append(Vector2(w+2,305))
		no.draw_colored_polygon(pts,Color("485571").darkened(0.178*i))
	no.draw_rect(Rect2(0,277,w,223),Color("183252"))
	for i in 106:
		var h:=sorte(i)*218
		var p:=Vector2(moon+(sorte(i+65)-0.5)*(160+h),281+h)
		p.x+=sin(2*s+i)*11
		no.draw_line(p,p+Vector2(29*sorte(i),0),tom("ffd8bb",0.09+sorte(2*i)*0.4),1+2*sorte(i+68))
	var onda:=sin(2.3*s)
	origem(Vector2(x,18+3*onda+15*u),1.09)
	var a:=Color("b66c62")
	var b:=Color("7f4051")
	var c:=Color("462b44")
	var d:=Color("e3a17d")
	for l in [-1.0,1.0]:
		linha(Vector2(l*21,226),Vector2(l*23,336),b,43)
		var o:=Vector2(l*40,102)
		var cot:=Vector2(l*(61+5*onda),158)
		var mao:=Vector2(l*(102+7*onda),203+8*onda)
		linha(o,cot,b,20)
		linha(cot,mao,b,15)
		linha(cot+Vector2(1,-3),mao-Vector2(2,3),a,7)
		elipse(mao,13,5,a)
	linha(Vector2(0,54),Vector2(0,96),b,29)
	pol([-15,72,-22,84,-49,96,-35,127,-27,156,-35,185,-46,215,-39,241,35,241,48,214,34,185,28,156,37,126,50,96,19,84,14,70],a)
	elipse(Vector2(-21,220),26,31,b)
	elipse(Vector2(21,220),27,31,b)
	elipse(Vector2(-21,215),25,26,a)
	elipse(Vector2(21,215),25,27,a)
	pol([-39,111,-4,126,-1,178,0,204,-12,198,-39,204,-27,158],b)
	pol([18,86,51,98,37,115,25,159,29,177,18,160,33,106],d)
	linha(Vector2(0,122),Vector2(0,178),b,2.5)
	linha(Vector2(2,213),Vector2(0,236),b,2.1)
	elipse(Vector2(2,50),30,38,c)
	elipse(Vector2(-10,23),21,16,c)
	linha(Vector2(13,52),Vector2(18+onda*4,83),c,12)
	linha(Vector2(17,82),Vector2(13+4*onda,112),c,3.4)
	elipse(Vector2(-5,26),11,4,Color("734458"))
	origem()
	var agua:=336.0-47*u+5*onda
	no.draw_rect(Rect2(x-66,agua,132,435-agua),Color("183252"))
	for j in 13:
		var r:=fposmod(s*0.34+j/13.0,1.0)
		var y:=agua+82*r
		var v:=PackedVector2Array()
		for i in 26:
			var ang:=PI*i/25
			v.append(Vector2(x+(80+172*r)*cos(ang),y+19*r*sin(ang)))
		no.draw_polyline(v,tom("e6dcc9",0.68*(1-r)),1.53,true)
