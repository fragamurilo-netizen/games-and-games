extends Node3D
## bash tools/run.sh surface_contact_test
## Contatos e volume de areia em unidades físicas, separados da pontuação.
var checks := 0
var bad := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		bad += 1
		print("FALHA ", label)


func _ready() -> void:
	Sport.draw_anim = true
	_sand()
	_sea()
	for rate: int in [30, 60, 120]:
		_pool(rate)
		_pad(rate)
	print("Contatos de superfície · %d verificações · %d falhas" % [checks,bad])
	get_tree().quit(int(bad > 0))


func _sand() -> void:
	var size := Rect2(-1,-1,2,2)
	var dry := Sand.make(self,size,0,0,0,{"res":0.02,"umido":0.0},false)
	var wet := Sand.make(self,size,0,0,0,{"res":0.02,"umido":1.0},false)
	for bed: Sand in [dry,wet]:
		bed.dent(Vector3.ZERO, 0.4, 0.125, 0.21, 0.05)
		var cavity := 0.0
		var crest := 0.0
		for h in bed.h:
			cavity -= minf(h,0)
			crest += maxf(h,0)
		check(cavity>crest and crest>0,"crista limitada à areia efetivamente deslocada")
		var first := bed.surface(Vector3.ZERO)
		for j in 28:
			bed.dent(Vector3.ZERO,0.4,0.125,0.21,0.05)
		var stamp := bed.h.duplicate()
		bed.dent(Vector3.ZERO,0.4,0.125,0.21,0.05)
		check(bed.h == stamp and bed.surface(Vector3.ZERO) >= first*1.23,"solo compactado para de ceder")
		check(bed.compact[bed._index(Vector3.ZERO)] > 0,"compactação localizada")
		bed.grains.emit(Vector3.ZERO,Vector3.RIGHT,1.0)
		print("Umidade %.0f%% · profundidade %.1f mm · %d grupos de grãos" % [100*bed.wetness,-1000*first,bed.grains.count])
	check(dry.surface(Vector3.ZERO)<wet.surface(Vector3.ZERO),"solo solto cede mais")
	check(dry.grains.count>wet.grains.count,"água aglomera os grãos")
	check(dry.grains._r[0]<wet.grains._r[0] and dry.grains._v[0].length()>wet.grains._v[0].length(),"grupo úmido mais pesado")
	wet.rake()
	check(Array(wet.compact).max()==0 and Array(wet.h).min()==0.0,"rastelo restaura a camada superficial")
	dry.free()
	wet.free()


func _sea() -> void:
	var sea := Sea.make(self,{"raio":12.0,"corrente":Vector2(0.25,-0.5),"vida":2.0})
	var p := Vector3(0.125+0.25*sea.t,0,0.125-0.5*sea.t)
	sea.foam(p,0.5,1.0)
	var sample0 := sea._img.get_pixel(0,0)
	check(is_equal_approx(sample0.g,1.0) and sample0.b==0 and sample0.a==0,"posição no referencial da corrente")
	check(sea._img.get_pixel(511,511).a==-1 and sea._img.get_pixel(511,511).b==-1,"rastro cruza a origem sem corte")
	sea.t += 1.0
	p += Vector3(0.25,0,-0.5)
	sea.foam(p,0.5,0.50)
	check(sea._img.get_pixel(0,0)==sample0,"sinal fraco não apaga espuma recente")
	sea.foam(p,0.5,0.73)
	check(absf(sea._img.get_pixel(0,0).g-0.73)<0.001,"decaimento usa a duração configurada")
	p.x += Sea.SIDE
	sea.foam(p,0.5,0.1)
	var other := sea._img.get_pixel(0,0)
	check(other.b==1 and other.g<0.11,"nova região não herda o rastro anterior")
	check(sea.normal(2,3).is_normalized(),"normal física da água")
	sea.free()


func _pool(rate: int) -> void:
	var dt := 1.0 / rate
	var w := AguaPiscina.new()
	w._fontes.resize(AguaPiscina.MAX_FONTES*8)
	w.centro = Vector3(0,-0.12,0)
	w._analitica = true
	w._aneis.resize(AguaPiscina.MAX_ANEIS)
	w.mat = ShaderMaterial.new()
	w.mat.shader = load("res://agua/shaders/piscina.gdshader")
	var v := Vector3(2,-3,0)
	var point := w.centro + Vector3(1,0,2)
	var air := point-v*dt*0.30
	var below := point+v*dt*0.70
	w.contato(air,below,dt,true)
	check(w._passos.size()==1 and absf(float(w._passos[0][0])-point.x)<0.00001,"entrada da mão interpolada")
	check(w._n==1 and w._fontes[3]<0 and w._fontes[5]>0,"impulso descendente e bolhas")
	check(w._ativos==1 and absf(w._aneis[0].x-point.x)<0.00001,"anel de compatibilidade no ponto de contato")
	w.contato(below,air,dt,true)
	check(w._passos.size()==1,"recuperação do braço não repete a entrada")
	check(w.contato(point+Vector3.UP,point+Vector3.DOWN,dt,false)==0.0,"troca de pose não cria jato")
	check(w.contato(point+Vector3.DOWN,point+Vector3.DOWN+v*dt,dt,false)==0.0,"pé em profundidade sem respingo na superfície")
	var kick := w.contato(air,below,dt,false)
	check(kick>0.25 and w._passos.size()==2,"pernada efetiva")
	print("Piscina %d Hz · impulso da braçada %.4f · espuma junto ao pé %.4f" % [rate,w._passos[0][3],kick])
	for i in 110:
		w.bate(point)
		w.fonte(Vector2.ZERO,0.10,1.0)
	check(w._n==AguaPiscina.MAX_FONTES and w._ativos==AguaPiscina.MAX_ANEIS,"lotes com limites de GPU")
	w.avancar(dt)
	w.avancar(1.4)
	check(w._ativos==0 and w._n==0 and w._passos.is_empty(),"sem ondas após dissipação")
	w.free()


func _pad(rate: int) -> void:
	var dt := 1.0 / rate
	var mat := Sport.Padding.new()
	mat.extent = Vector2.ONE
	mat.pads.resize(mat.LIMIT)
	for i in 2:
		var p := Vector3(0,float(mat.CLEARANCE[8]),0)
		mat.press(i,8,p+Vector3.UP*4*dt,dt)
		mat.press(i,8,p,dt,0.78 if i==0 else 1.25)
	check(mat.pads[1].w>mat.pads[0].w,"resposta ao peso no joelho")
	var peak := mat.pads[1].w
	for i in int(rate/10):
		mat.step([],dt)
	var ratio := mat.pads[1].w/peak
	check(absf(ratio - 4*exp(-3.0))<0.0001,"retorno crítico após 100 ms")
	print("Tatame %d Hz · pico %.2f mm · após 100 ms %.2f mm" % [rate,peak*1000,mat.pads[1].w*1000])
