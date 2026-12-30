class_name Moda
extends RefCounted
## Corte, cor e acabamento do figurino pessoal. A escala é a do esqueleto de Corpo.
const PALETAS := [["Original"], ["Meia-noite","28354c","192332","e9d8b0"], ["Areia","d8bb92","5e5049","fff1df"], ["Cereja","912c43","272331","ffdfb9"], ["Petróleo","266b67","203a45","e2cfaa"], ["Gelo","c0cfdb","384b68","292d42"]]
const PES := {"auto":"Do conjunto", "tenis":"Tênis de couro", "corrida":"Tênis esportivo", "bota":"Bota de cano curto", "mocassim":"Mocassim", "salto":"Scarpin"}

static func disponiveis(ano: int) -> Array:
	return Corpo.ROUPAS.keys().filter(func(k): return int(Corpo.ROUPAS[k].get("desde", 99999)) <= ano)

static func escolher(p: Dictionary, ano: int) -> String:
	var v := disponiveis(ano)
	if p.sexo == "F": v = v.filter(func(k): return k not in ["terno_moderno", "terno_cruzado", "terno_festa"])
	else: v = v.filter(func(k): return k not in ["saia_lapis","vestido_midi","vestido_curto","tenista","saia_midi","short_alfaiataria","cropped","metal","seda","cetim","tweed","canelado","colete_moderno"])
	var i := absi(hash([p.get("visual",p.id), "atelier"]))
	return v[i % v.size()]

## Menor de 18 veste só roupa do dia a dia, uniforme ou traje de época fechado. Qualquer outro pedido vira uma destas peças.
const JOVEM := ["camiseta", "polo", "camisa", "xadrez", "moletom", "varsity", "track", "urban", "marinheiro", "oversized", "malha", "colete", "terno", "terno_cinza", "blazer", "tunica", "manto", "rei", "epoca_m", "hanbok", "hanbok_m", "quimono", "sherwani", "espacial"]

static func jovem(ch: String, menina: bool, semente: int) -> String:
	var a := ch.get_slice("~", 0)
	if a in JOVEM: return a
	if a.begins_with("gala") or a in ["smoking", "smoking_branco", "terno_risca", "terno_festa", "terno_moderno", "vestido"]: return "blazer" if menina else "terno_cinza"
	if a in ["epoca_f", "armadura", "toga", "sari"]: return "tunica"
	return ["camiseta", "xadrez", "moletom", "polo", "oversized", "camisa"][absi(semente) % 6]

static func aceita(ch: String, ano: int) -> bool:
	var a := ch.split("~")
	if a.size() not in [1,3] or not Corpo.ROUPAS.has(a[0]): return false
	var r: Dictionary = Corpo.ROUPAS[a[0]]
	if not r.has("moda") or r.desde > ano: return false
	return a.size() == 1 or (a[1].is_valid_int() and int(a[1]) in range(PALETAS.size()) and PES.has(a[2]))

static func modelo(ch: String, padrao := "camiseta") -> Dictionary:
	var a := ch.split("~")
	var r: Dictionary = Corpo.ROUPAS.get(a[0], Corpo.ROUPAS[padrao]).duplicate()
	if a.size() == 3 and aceita(ch,9999):
		var cor: Array = PALETAS[int(a[1])]
		if cor.size() > 1:
			r.c1 = cor[1]
			r.c2 = cor[2]
			r.c3 = cor[3]
		if a[2] != "auto": r.pe = a[2]
	return r

static func nome(ch: String) -> String:
	return modelo(ch).get("nome", ch.capitalize())

static func _linha(s: Svg, pts: Array, cor: Color, esp: float) -> void:
	s.traco(Svg.curva(PackedVector2Array(pts)),cor,esp)

static func _ponto(s: Svg, p: Vector2, tam := 0.063) -> void:
	s.forma(Svg.oval(p,tam,tam),s.linear(p-Vector2.ONE*tam,p+Vector2.ONE*tam,[[0,Color("ffedba")],[0.5,Color("be965f")],[1,Color("543722")]]))
	s.pinta(Svg.oval(p-Vector2.ONE*tam*0.36,tam*0.29,tam*0.26),Color("fff6d2"))

static func trama(s: Svg, m: String, cor: Color, comp: float) -> void:
	var fio := Color(cor.lightened(0.56),0.34)
	if m in ["listra","polo","canelado","tweed","linho"]:
		for k in 42:
			var x := -2.05+0.1*k
			_linha(s,[Vector2(x,1.22),Vector2(x*0.94,3.4),Vector2(x*1.03,comp)],fio,0.025 if m=="canelado" else 0.013)
	if m in ["listra","tweed"]:
		for k in 22:
			var y := 1.94+k*0.285
			_linha(s,[Vector2(-2.2,y),Vector2(0,y+0.12),Vector2(2.2,y)],Color("243346") if m=="listra" else fio,0.113 if m=="listra" else 0.054)
			if m=="tweed": s.traco(Svg.ret(-2.2,y+0.09,4.4,0.014),Color(0.15,0.04,0.065,0.25),0.025)

static func tronco(c: Corpo) -> void:
	var s := c.s
	var m: String = c.ro.moda
	var a := c.c1
	var b := c.c3
	var luz := c.cla(a,0.6,0.55)
	var esc := c.esc(a,0.74,0.76)
	var curta: bool = c.ro.corte in ["curta","lapis","plissada"] or m in ["canelado","colete","ombro","cetim"]
	var fim := 0.304 if curta else (0.48 if m=="alfaiate" else (0.43 if m in ["linho","box","sarja"] else 0.37))
	var folga := 0.05 if m in ["canelado","colete","ombro","cetim"] else (0.31 if m in ["box","capuz","track","varsity"] else 0.19)
	var h := c.y(fim)
	var gola := c.pc+0.13
	var w := c.ch+folga
	if m in ["terno","smoking","duplo"]:
		var branco := Color("fff8ed")
		c._peca(0.0,0.322,branco,1.5,0.12,-0.12)
		c._gola_camisa(branco)
		if m=="smoking": c._borboleta(b)
		else: c._gravata(b)
		c._corpo_do_casaco(0.12,0.49,0.08,0.0)
		for l in [-1.0,1.0]:
			var ombro := c._lado(0.12,0.49,0.08,0.0)
			ombro.append(Vector2(0.19,c.y(0.49)))
			ombro.append(Vector2(-0.37 if m=="duplo" else -0.053,c.y(0.302)))
			ombro.append(Vector2(gola*0.82,1.57))
			s.em(Vector2.ZERO,1,0,l<0)
			var corte := Svg.curva(ombro,true,0.081)
			s.forma(corte,c._pano(a,w))
			s.traco(corte,esc,0.033)
			s.recorta(corte)
			c._dobras(a)
			s.fecha()
			s.pinta(Svg.ret(0.54,c.y(0.365),0.68,0.15,0.03),c.cla(a,0.092))
			s.traco(Svg.reta([Vector2(0.55,c.y(0.365)),Vector2(1.21,c.y(0.365))],false),esc,0.027)
			if l>0:
				s.pinta(Svg.reta([Vector2(0.79,2.8),Vector2(1,2.64),Vector2(1.09,2.74),Vector2(1.23,2.68),Vector2(1.31,2.8)]),branco)
				s.pinta(Svg.ret(0.78,2.8,0.53,0.069),c.cla(a,0.12))
			s.fecha()
		c._lapela(c.cla(a,0.10 if m=="smoking" else 0.032),0.289,0.39)
		for i in 2:
			_ponto(s,Vector2(0.32 if m=="duplo" else 0.08,c.y(0.294+i*0.062)))
			if m=="duplo": _ponto(s,Vector2(-0.32,c.y(0.294+i*0.062)))
		return
	if m in ["cetim","ombro","colete"]:
		var des := c._lado(folga,fim,0.20,-0.18)
		des[2]=Vector2(c.ch-0.16,1.71)
		des[3]=Vector2(c.ch+0.02,2.30)
		var d := c._corpo_de(des,2.6)
		if m=="cetim":
			d=Svg.curva(PackedVector2Array([Vector2(-c.ch,2.35),Vector2(-0.75,2.25),Vector2(0,2.57),Vector2(0.75,2.25),Vector2(c.ch,2.35),Vector2(c.ch,3.21),Vector2(c.ci+0.09,h),Vector2(0,h+0.11),Vector2(-c.ci-0.09,h),Vector2(-c.ch,3.21)]),true)
			for j in [-1.0,1.0]: s.traco(Svg.reta([Vector2(j*0.92,1.53),Vector2(j*0.95,2.44)],false),a,0.09)
		elif m=="ombro":
			d=Svg.curva(PackedVector2Array([Vector2(-gola,1.28),Vector2(-c.so+0.18,1.83),Vector2(-c.ch-0.02,3.1),Vector2(-c.ci-0.06,h+0.04),Vector2(c.ci+0.05,h+0.08),Vector2(c.ch+0.02,2.68),Vector2(0.2,2.23)]),true)
		if s.molde:
			s.molde.material=c.material_do_pano()
			s.molde.parte(d,0.62,0.12)
		s.forma(d,c._pano(a,w))
		s.recorta(d)
		c._dobras(a)
		if s.molde: Membros.pregas_tronco(c,"justa" if m=="colete" else "seda",fim,folga)
		for i in 7 if not s.molde else 0:
			var y := 2.3+i*0.29
			_linha(s,[Vector2(-w,y-0.35),Vector2(-0.36,y+0.12),Vector2(w,y+(0.67 if m=="ombro" else -0.25))],c.cla(a,0.66,0.23),0.06)
		s.fecha()
		if m=="colete":
			c._botoes(0,2.98,h-0.17,4,Color("a47745"),0.077)
			for l in [-1.0,1.0]: _linha(s,[Vector2(l*0.54,2.7),Vector2(l*0.46,3.76),Vector2(l*0.44,h)],esc,0.023)
		else:
			_linha(s,[Vector2(-0.48,1.49),Vector2(0,1.98),Vector2(0.48,1.49)],Color("e7c37e"),0.032)
			_ponto(s,Vector2(0,2.01))
		return
	var d := c._peca(folga, fim, a,1.57,0.13,0.05)
	s.recorta(d)
	trama(s,m,a,h)
	for i in 4 if not s.molde else 0:
		var y := h - 0.27 - i*0.14
		_linha(s,[Vector2(-w,y-0.23),Vector2(-0.4,y+0.03),Vector2(0.9,y+0.13)],c.esc(a,0.67,0.25),0.034)
	if m in ["track","box"]:
		if m=="track":
			s.pinta(Svg.reta([Vector2(-2,1.55),Vector2(0,2.79),Vector2(2,1.55),Vector2(2,2.39),Vector2(0,3.57),Vector2(-2,2.39)]),b)
			_linha(s,[Vector2(-2,2.5),Vector2(0,3.68),Vector2(2,2.5)],Color("ffead2"),0.09)
		else:
			s.pinta(Svg.oval(Vector2(0,3.15),0.84,0.84),b)
			for i in 8:
				var y := 3.09+0.115*i
				_linha(s,[Vector2(-0.93,y+0.05),Vector2(0.01,y-0.14),Vector2(0.95,y)],a,0.044+i*0.008)
	if m in ["bomber","capuz","varsity","track"]:
		s.pinta(Svg.ret(-2,h-0.25,4,0.46),c.esc(a,0.26))
		if m=="varsity":
			for k in 2: s.pinta(Svg.ret(-2,h-0.2+k*0.13,4,0.052),b)
	if m in ["jeans","sarja","tweed","bomber","linho","alfaiate","biker","varsity"]:
		var abertura := 0.24 if m in ["tweed","varsity","biker"] else (0.69 if m=="linho" else 0.46)
		var x := 0.08 if m=="alfaiate" else abertura
		var v := Svg.reta([Vector2(-0.74,1.3),Vector2(0.74,1.3),Vector2(x,3.86),Vector2(abertura,h+0.2),Vector2(-abertura,h+0.2),Vector2(-x,3.86)])
		s.forma(v,c._pano(b,0.58))
		if c.r.fino:      # a camiseta de dentro: sombra do casaco por cima dela e a ribana da gola
			for l in [-1.0,1.0]: s.suave(Svg.fita(PackedVector2Array([Vector2(l*0.72,1.4),Vector2(l*lerpf(0.72,x,0.6),2.8),Vector2(l*x,3.9)]),PackedFloat32Array([0.16,0.2,0.16])),c.esc(b,0.7,0.5),0.07,4)
			var beira := PackedVector2Array([Vector2(-gola,1.3),Vector2(-gola*0.62,1.72),Vector2(0,1.94),Vector2(gola*0.62,1.72),Vector2(gola,1.3)])
			s.traco(Svg.curva(beira),c.esc(b,0.3,0.8),0.1)
			s.traco(Svg.curva(beira),c.cla(b,0.06),0.075)
			s.traco(Svg.curva(beira),c.esc(b,0.35,0.35),0.075,'stroke-dasharray="1.2 2.2"')
		else:
			s.traco(v,esc,0.055)
			_linha(s,[Vector2(-gola,1.34),Vector2(0,1.98),Vector2(gola,1.34)],c.esc(b,0.45),0.07)
		if m in ["alfaiate","biker"]:
			c._lapela(c.cla(a,0.075),0.28,0.36)
			for j in 2: _ponto(s,Vector2(-0.14,4.15+0.59*j))
			if m=="biker":
				s.traco(Svg.reta([Vector2(-0.7,h),Vector2(1.14,2.5)],false),Color("b7b7b3"),0.081)
		elif m in ["jeans","linho","sarja"]:
			c._gola_camisa(c.cla(a,0.10),true)
		for l in [-1.0,1.0]:
			var x1: float = l*w*0.65
			if m in ["jeans","sarja","tweed"]:
				var sy := 2.66 if m!="tweed" else 3.22
				var fio := Color("cda779") if m=="jeans" else luz
				s.traco(Svg.reta([Vector2(l*0.68,2.34),Vector2(l*w,2.52)],false),fio,0.03)
				s.traco(Svg.reta([Vector2(x1,2.45),Vector2(x1*0.88,h)],false),fio,0.035)
				s.pinta(Svg.ret(x1-0.34,sy,0.68,0.79,0.05),c.esc(a,0.1,0.76))
				s.traco(Svg.ret(x1-0.34,sy,0.68,0.79,0.05),fio,0.024)
				var pat := Svg.reta([Vector2(x1-0.37,sy),Vector2(x1+0.37,sy),Vector2(x1+0.34,sy+0.22),Vector2(x1,sy+0.34),Vector2(x1-0.34,sy+0.22)])
				s.pinta(pat,c.cla(a,0.06))
				s.traco(pat,esc,0.026)
				_ponto(s,Vector2(x1,sy+0.22))
			elif m=="varsity" and l>0:
				s.pinta(Svg.reta([Vector2(0.69,2.44),Vector2(1.29,2.44),Vector2(1.24,2.97),Vector2(1,3.2),Vector2(0.74,2.97)]),b)
				s.traco(Svg.reta([Vector2(0.84,2.6),Vector2(1,2.95),Vector2(1.14,2.6)],false),a,0.069)
			elif m=="alfaiate":
				s.pinta(Svg.ret(x1-0.36,h-1.28,0.72,0.16,0.027),c.cla(a,0.065))
				s.traco(Svg.reta([Vector2(x1-0.36,h-1.1),Vector2(x1+0.36,h-1.1)],false),esc,0.032)
			if m=="bomber":
				s.traco(Svg.reta([Vector2(l*0.62,h-0.63),Vector2(l*1.21,h-1.3)],false),esc,0.12)
		if m in ["jeans","sarja","tweed","varsity"]:
			for i in 5: _ponto(s,Vector2(abertura+0.12,2.42+(h-2.64)*i/4))
		if m=="bomber":
			for l in [-1.0,1.0]: s.traco(Svg.reta([Vector2(l*0.8,1.36),Vector2(l*0.56,3.7),Vector2(l*0.57,h)],false),Color("afa787"),0.044)
	elif m=="polo":
		c._gola_camisa(b,true)
		c._vao(0.117,0.03,c.r.pele)
	elif m=="capuz":
		s.pinta(Svg.reta([Vector2(-1.17,h-0.21),Vector2(-0.77,h-1.17),Vector2(0.77,h-1.17),Vector2(1.17,h-0.21)]),c.esc(a,0.13))
		for l in [-1.0,1.0]:
			s.traco(Svg.reta([Vector2(l*0.73,h-1.2),Vector2(l*1.12,h-0.45)],false),luz,0.043)
			if not c.r.fino: s.traco(Svg.reta([Vector2(l*0.29,1.86),Vector2(l*0.31,3.32)],false),b,0.051)
	else:
		_linha(s,[Vector2(-gola,1.35),Vector2(0,1.82),Vector2(gola,1.35)],esc,0.09)
	if m=="track":
		s.pinta(Svg.ret(-0.035,1.38,0.07,h),Color("e4e4d8"))
		_ponto(s,Vector2(0,2.08))
	s.fecha()
	if m in ["canelado","bomber","capuz","track","varsity"]:
		if c.r.fino:
			_gola_pronta(c,m,a,b,luz)
			return
		var cap := m=="capuz"
		var g := gola+(0.5 if cap else 0.075)
		var cola := Svg.curva(PackedVector2Array([Vector2(-g,1.24),Vector2(0,1.45),Vector2(g,1.24),Vector2(g+0.03,1.63),Vector2(0,2.09 if cap else 1.76),Vector2(-g-0.03,1.63)]),true)
		s.forma(cola,c._pano(a.darkened(0.08),g))
		_linha(s,[Vector2(-g,1.32),Vector2(0,1.56),Vector2(g,1.32)],b if m=="varsity" else luz,0.062)
	if m in ["canelado","box","listra"]:
		_linha(s,[Vector2(-gola,1.48),Vector2(0,2.35),Vector2(gola,1.48)],Color("d9b876"),0.031)
		_ponto(s,Vector2(0,2.4),0.095)


## Golas que sobem no pescoço, no desenho fino: rolê, ribana de jaqueta, corta-vento com zíper e capuz caído nos ombros.
static func _gola_pronta(c: Corpo, m: String, a: Color, b: Color, luz: Color) -> void:
	var s := c.s
	var p := c.pc
	if m=="capuz":
		c.capuz(a)
		for l in [-1.0,1.0]: c.cordao(l,b)
		return
	var alta := m=="canelado"
	var topo := PackedVector2Array([Vector2(-p-0.06,1.0 if alta else 1.17),Vector2(-p*0.62,1.27 if alta else 1.45),Vector2(0,1.36 if alta else 1.56),Vector2(p*0.62,1.27 if alta else 1.45),Vector2(p+0.06,1.0 if alta else 1.17)])
	var pe := PackedVector2Array([Vector2(p+0.2,1.36),Vector2(p*0.78,1.66),Vector2(0,1.83),Vector2(-p*0.78,1.66),Vector2(-p-0.2,1.36)])
	if m=="track":
		topo=PackedVector2Array([Vector2(-p-0.1,1.08),Vector2(-p*0.7,1.38),Vector2(-0.1,1.6),Vector2(0,1.76),Vector2(0.1,1.6),Vector2(p*0.7,1.38),Vector2(p+0.1,1.08)])
		pe=PackedVector2Array([Vector2(p+0.26,1.4),Vector2(p*0.85,1.76),Vector2(0,1.99),Vector2(-p*0.85,1.76),Vector2(-p-0.26,1.4)])
	s.suave(Svg.fita(pe,PackedFloat32Array([0.05,0.14,0.18,0.14,0.05])),c.esc(a,0.8,0.55),0.05,4)                 # a gola faz sombra no peito
	var volta := topo.duplicate()
	volta.append_array(pe)
	var d := Svg.curva(volta,true,0.1)
	var cor := a.darkened(0.06) if m!="bomber" else a.darkened(0.2)
	s.forma(d,c._pano(cor,p+0.25))
	s.recorta(d)
	var n := 26
	for i in n+1:      # canelado: um gomo claro e um escuro que acompanham a volta do pescoço
		var u := lerpf(-1.0,1.0,float(i)/n)
		var x0 := (p+0.04)*sin(u*PI*0.5)
		var x1 := (p+0.2)*sin(u*PI*0.5)
		var f := cos(u*PI*0.5)
		s.traco(Svg.reta([Vector2(x0,lerpf(topo[0].y,topo[topo.size()/2].y,f)-0.05),Vector2(x1,lerpf(1.4,1.99,f)+0.05)],false),c.esc(cor,0.5,0.34 if m!="track" else 0.05),0.017)
	if m=="varsity":
		for k in 2: s.traco(Svg.curva(PackedVector2Array([Vector2(-p-0.16,1.24+k*0.075),Vector2(-p*0.7,1.52+k*0.075),Vector2(0,1.65+k*0.075),Vector2(p*0.7,1.52+k*0.075),Vector2(p+0.16,1.24+k*0.075)])),b,0.034)
	s.suave(Svg.fita(topo,PackedFloat32Array([0.05,0.09,0.1,0.09,0.05]) if topo.size()==5 else PackedFloat32Array([0.05,0.09,0.1,0.1,0.1,0.09,0.05])),c.cla(cor,0.35,0.45),0.03,3)
	s.fecha()
	s.traco(Svg.curva(topo),c.cla(cor,0.3,0.7),0.014)
	if alta:      # a dobra do rolê
		s.traco(Svg.curva(PackedVector2Array([Vector2(-p-0.13,1.2),Vector2(-p*0.7,1.5),Vector2(0,1.62),Vector2(p*0.7,1.5),Vector2(p+0.13,1.2)])),c.esc(cor,0.55,0.4),0.025)
	if m=="track":
		s.traco(Svg.reta([Vector2(0,1.76),Vector2(0,2.02)],false),Color("cfcfc6"),0.045)
		s.traco(Svg.reta([Vector2(0,1.76),Vector2(0,2.02)],false),Color("6f6f6a"),0.045,'stroke-dasharray="1.4 1.6"')


static func pulso(c: Corpo, b: Vector2, p: Vector2, l: float, r: float) -> void:
	if l>0: return
	var eixo := (p-b).normalized()
	var v := eixo.orthogonal()*r*1.15
	var q := p-eixo*0.17
	c.s.traco(Svg.reta([q-v,q+v],false),Color("32272b"),0.151)
	c.s.pinta(Svg.oval(q,0.139,0.139),Color("d5b475"))
	c.s.pinta(Svg.oval(q,0.096,0.096),Color("263344"))
	c.s.traco(Svg.reta([q,q+Vector2(0.026,-0.063)],false),Color.WHITE,0.018)

static func manga(c: Corpo, o: Vector2, b: Vector2, p: Vector2, l: float, a: Color, curta: bool, fim: Vector2, w: float) -> void:
	var s := c.s
	var m: String = c.ro.moda
	var eixo := (b-o).normalized() if curta else (p-b).normalized()
	var v := eixo.orthogonal()*(w*0.72)
	var punho := c.c1.darkened(0.2)
	for i in 3:
		var q := fim-eixo*(0.033+0.078*i)
		s.traco(Svg.reta([q-v,q+v],false),c.c3 if (i==1 and m in ["polo","varsity","track"]) else punho,0.09)
	if m in ["track","varsity"]:
		for i in 2:
			var u := Vector2(l*(0.125+i*0.15),0)
			_linha(s,[o+u-Vector2(0,0.56),o.lerp(b,0.4)+u,b+u,fim+u],c.c1 if m=="varsity" else Color("f4ddbc"),0.077)
	if m in ["listra","tweed","canelado","linho","polo"]: trama(s,m,a,fim.y)
	if m in ["jeans","sarja","biker","bomber"]:
		var u := Vector2(l*0.21,0)
		_linha(s,[o+u,b+u,p+u*0.66],c.cla(a,0.48,0.48),0.037)
		if l>0 and m=="bomber":
			s.pinta(Svg.ret(o.x-0.04,o.y+0.41,0.53,0.82,0.07),punho)
			s.pinta(Svg.ret(o.x+0.04,o.y+0.51,0.069,0.65),Color("bdab89"))
			s.pinta(Svg.ret(o.x+0.04,o.y+0.48,0.32,0.12),Color("c3492f"))
	if m in ["alfaiate","tweed","sarja","linho","jeans"]:
		for i in 3: _ponto(s,fim-eixo*(0.21+i*0.136)+v*l*0.31,0.043)

static func sapato(c: Corpo, pe: String, x: float, l: float) -> void:
	var s := c.s
	s.em(Vector2(x,c.tot-1.01),1,0,l<0)
	var casual := pe in ["tenis","corrida"]
	var a := Color("f5eedf") if casual else Color("30252a")
	if pe=="salto": a=c.c1.darkened(0.37)
	if pe=="bota":
		s.forma(Svg.ret(-0.32,-1.64,0.62,1.37,0.057),c._pano(a,0.41))
		s.pinta(Svg.ret(0.02,-1.53,0.22,0.87,0.055),a.lightened(0.12))
	elif pe=="salto":
		s.pinta(Svg.ret(-0.21,-0.42,0.075,0.42),a)
	var salto := pe=="salto"
	var p := Svg.curva(PackedVector2Array([Vector2(-0.32,-0.1),Vector2(-0.28,-0.58),Vector2(-0.05,-0.38 if salto else -0.72),Vector2(0.22,-0.56),Vector2(0.48,-0.36),Vector2(0.75,-0.25),Vector2(0.81,-0.1),Vector2(0.64,-0.047),Vector2(0.06,-0.04)]),true)
	s.forma(p,s.linear(Vector2(-0.34,-0.27),Vector2(0.6,-0.57),[[0,c.esc(a,0.49)],[0.58,a],[0.75,c.cla(a,0.25)],[1,c.esc(a,0.25)]]))
	if not salto:
		_linha(s,[Vector2(-0.267,-0.102),Vector2(0.28,-0.084),Vector2(0.746,-0.108)],Color("ece4cf") if casual else Color("14151a"),0.161)
		_linha(s,[Vector2(-0.26,-0.041),Vector2(0.32,-0.027),Vector2(0.73,-0.042)],Color("362e2a"),0.048)
	if casual:
		s.pinta(Svg.reta([Vector2(-0.25,-0.51),Vector2(0.03,-0.36),Vector2(0.46,-0.35),Vector2(0.035,-0.22),Vector2(-0.26,-0.31)]),c.c1.darkened(0.2))
		for i in 3: s.pinta(Svg.ret(-0.035+0.065*i,-0.56+0.068*i,0.25,0.027),Color("9f9588"))
		if pe=="corrida": s.pinta(Svg.ret(0.38,-0.236,0.35,0.087,0.035),Color("d46131"))
	elif pe=="mocassim": _ponto(s,Vector2(0.18,-0.37),0.064)
	s.fecha()

static func pernas(c: Corpo) -> void:
	var s := c.s
	var tipo: String = c.ro.corte
	var a := c.c2
	var q := c.qu
	var y := c.y(0.41)
	var ini := c.y(0.293)
	var perna := clampf(1+0.31*c.gord+0.16*c.mus+0.16*float(c.p.get("pernas",0)),0.8,1.56)
	var saia := tipo in ["saia","plissada","curta","lapis","vest_curto","vest_midi"]
	var bermuda := tipo in ["bermuda","short"]
	var clara := c.cla(a,0.42,0.39)
	var sombra := c.esc(a,0.66,0.59)
	for l in [-1.0,1.0]:
		var pose: Array = c.pose.get("pe" if l<0 else "pd",[3,0])
		var p := Vector2(l*q*0.49,y)
		var j := p+c._dir(l,pose[0]-2.5)*c.alt*0.28
		var t := j+c._dir(l,pose[0]-2.75-pose[1])*c.alt*0.25
		t.y=c.tot-1.52
		if saia or bermuda or c.ro.pe=="salto":
			var pts:=PackedVector2Array([p,p.lerp(j,0.37),p.lerp(j,0.74),j,j.lerp(t,0.17),j.lerp(t,0.32),j.lerp(t,0.59),j.lerp(t,0.89),t,t+Vector2(l*0.09,0.28)])
			var largura:=PackedFloat32Array([1.32*perna,1.25*perna,0.95*perna,0.73*perna,0.78*perna,0.83*perna,0.64*perna,0.42+0.15*(perna-1),0.44,0.39])
			var pele:=Svg.fita(pts,largura)
			s.forma(pele,s.linear(j-Vector2(0.57*perna,0),j+Vector2(0.48*perna,0),[[0,c.r.sombra(0.37)],[0.44,c.r.pele],[1,c.r.sombra(0.53)]]))
			s.recorta(pele)
			s.borrao(j+Vector2(0,-0.12),0.24,0.38,c.cla(c.r.pele,0.18,0.24),4)
			s.borrao(j+Vector2(0,0.16),0.28,0.152,c.esc(c.r.pele,0.26,0.22),4)
			s.fecha()
		sapato(c,c.ro.pe,t.x,l)
		if saia: continue
		if bermuda:
			var z := p.lerp(j,0.515 if tipo=="short" else 0.845)
			# Duas bocas com o vinco interno separado e a dobra inclinada da bainha.
			var fim := maxf(absf(z.x)+0.63*perna+0.1, q+0.06)
			var folga:=minf(0.20,0.08+maxf(0,absf(z.x)-0.61*perna))
			var calca:=Svg.curva(PackedVector2Array([Vector2(-l*0.1,y-0.2),Vector2(l*(q+0.085),y-0.2),Vector2(l*fim,y+0.47),Vector2(l*fim,z.y-0.06),Vector2(l*(fim*0.57),z.y+0.01),Vector2(l*folga,z.y+0.05),Vector2(l*0.031,y+0.86)]),true,0.036)
			s.forma(calca,s.linear(p-Vector2(0.68,0),p+Vector2(0.66,0.13),[[0,c.esc(a,0.31)],[0.36,c.cla(a,0.15)],[1,c.esc(a,0.31)]]))
			s.recorta(calca)
			var de:=Vector2(l*(fim+0.2),z.y-0.13)
			var ate:=Vector2(0,z.y-0.035)
			s.traco(Svg.reta([de,ate],false),c.cla(a,0.19),0.167)
			s.traco(Svg.reta([de-Vector2(0,0.08),ate-Vector2(0,0.08)],false),sombra,0.024)
			_linha(s,[Vector2(l*0.038,y+0.63),Vector2(l*folga,y+0.86),Vector2(l*(folga+0.06),z.y)],sombra,0.044)
			_linha(s,[Vector2(l*0.09,y+0.79),Vector2(l*0.33,y+0.92),Vector2(l*0.73,y+0.954)],clara,0.041)
			s.traco(Svg.reta([Vector2(l*(q-0.09),y),Vector2(l*(fim-0.14),z.y)],false),clara,0.033)
			s.fecha()
			continue
		var baixos: Array = {"cargo":[1.33,1.16,0.88],"reta":[1.14,1.04,0.99],"larga":[1.4,1.52,1.6],"slim":[0.85,0.77,0.58],"jogger":[1.17,1.07,0.62]}[tipo]
		for i in 3: baixos[i] *= lerpf(1.0,perna,0.87-i*0.27)
		var barra := t+Vector2(0,0.094 if tipo=="larga" else -0.045)
		var li := PackedVector2Array([p-Vector2(0,0.21),p.lerp(j,0.23),p.lerp(j,0.61),j,j.lerp(t,0.4),j.lerp(t,0.88),barra])
		var w := PackedFloat32Array([q+0.2,q+0.19,(q+baixos[0])*0.52,baixos[0],baixos[1],baixos[1],baixos[2]])
		if tipo=="larga": li[6].x += l*0.08
		var d := Svg.fita(li,w)
		s.forma(d,s.linear(j-Vector2(0.68,0),j+Vector2(0.66,0.13),[[0,c.esc(a,0.38)],[0.2,c.cla(a,0.13)],[0.5,a],[0.92,c.esc(a,0.35)],[1,c.esc(a,0.59)]]))
		s.recorta(d)
		var costura := PackedVector2Array()
		for i in li.size(): costura.append(li[i]+Vector2(l*w[i]*0.397,0))
		s.traco(Svg.curva(costura),clara,0.021)
		if tipo=="larga": _linha(s,[p,j,barra],clara,0.03)
		for k in [j,barra-Vector2(0,0.47)]:
			for i in 3:
				var z: Vector2=k+Vector2(0,i*0.123)
				_linha(s,[z+Vector2(l*0.67,-0.18),z+Vector2(l*0.31,0.04),z+Vector2(-l*0.11,0.017*i)],Color(sombra if i%2==0 else clara,0.27),0.043 if tipo!="larga" else 0.017)
		if tipo=="cargo":
			var p0 := p.lerp(j,0.47)+Vector2(l*0.39,0)
			s.pinta(Svg.ret(p0.x-0.32,p0.y,0.71,1.03,0.07),c.esc(a,0.16))
			s.traco(Svg.ret(p0.x-0.32,p0.y,0.71,1.03,0.07),clara,0.027)
			s.pinta(Svg.ret(p0.x-0.365,p0.y,0.8,0.28,0.03),c.cla(a,0.09))
			_ponto(s,p0+Vector2(0,0.14),0.045)
		s.pinta(Svg.ret(barra.x-1.0,barra.y-0.12,2,0.13),sombra)
		s.fecha()
	if saia:
		var raio := (2.23 if tipo in ["curta","plissada"] else (1.23 if tipo=="lapis" else 1.89))+c.gord*0.2
		var h := c.y({"curta":0.566,"vest_curto":0.59,"lapis":0.693,"vest_midi":0.785,"plissada":0.785}.get(tipo,0.942))
		if tipo in ["saia","vest_midi","vest_curto"]: a=c.c1
		var d := Svg.curva(PackedVector2Array([Vector2(-c.ci,ini),Vector2(0,ini-0.08),Vector2(c.ci,ini),Vector2(q+0.08,y),Vector2(raio,h),Vector2(0,h+0.16),Vector2(-raio,h),Vector2(-q-0.08,y)]),true,0.084)
		s.forma(d,c._pano(a,raio))
		s.recorta(d)
		var n := 15 if tipo in ["curta","plissada"] else (3 if tipo=="lapis" else 8)
		for i in n:
			var x := i*2.0/n-1.0
			var v := PackedVector2Array([Vector2(x*c.ci,ini),Vector2(x*q,y),Vector2(x*raio+0.17*sin(i),h+0.3)])
			var faixa := Svg.fita(v,PackedFloat32Array([0.019,0.077,0.177 if tipo=="plissada" else 0.39]))
			s.forma(faixa,s.linear(v[1],v[2],[[0,c.esc(a,0.18,0.13)],[0.56,c.esc(a,0.58,0.56)],[1,c.esc(a,0.37,0.37)]]))
			s.traco(Svg.curva(v),c.cla(a,0.68,0.42 if tipo=="plissada" else 0.23),0.037)
		s.borrao(Vector2(-q*0.63,y),0.34,1.92,c.cla(a,0.79,0.37),7)
		s.fecha()
		return
	s.forma(Svg.curva(PackedVector2Array([Vector2(-c.ci-0.04,ini),Vector2(0,ini-0.07),Vector2(c.ci+0.04,ini),Vector2(q+0.08,y),Vector2(q-0.08,y+0.43),Vector2(0,y+0.84),Vector2(-q+0.08,y+0.43),Vector2(-q-0.08,y)]),true),c._pano(a,q))
	s.pinta(Svg.ret(-c.ci-0.07,ini+0.06,c.ci*2+0.14,0.245),Color("372b26"))
	s.traco(Svg.ret(-0.16,ini+0.081,0.32,0.191,0.03),Color("d9b06e"),0.052)
	s.traco(Svg.reta([Vector2(0,ini+0.34),Vector2(0,y+0.72)],false),sombra,0.027)
	for l in [-1.0,1.0]: _linha(s,[Vector2(l*(q-0.19),y+0.06),Vector2(l*(q-0.49),y+0.31),Vector2(l*(q-0.76),y+0.31)],clara,0.031)
