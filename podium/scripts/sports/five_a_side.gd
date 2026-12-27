extends RefCounted
## Variantes de futebol com goleiro, fixo, alas e pivô.
const FORM := [Vector2(0,0.055),Vector2(0,0.27),Vector2(-0.72,0.53),Vector2(0.72,0.53),Vector2(0,0.80)]
const RULES := {
	"futsal": {"n":2,"nome":"TEMPO","extra":16.0,"pen":true,"spot":6.0,"min_extra":10},
	"areia": {"n":3,"nome":"PERÍODO","extra":9.0,"pen":true,"spot":9.0,"min_extra":3}
}


static func configure(base: Dictionary, beach: bool) -> Dictionary:
	var cfg := base.duplicate()
	cfg.merge({"n":5,"craque":4,"HL":18.0 if beach else 20.0,"HW":13.5 if beach else 10.0,
		"gw":2.75 if beach else 1.5,"gh":2.2 if beach else 2.0,"gd":1.35,
		"kit":"praia" if beach else "futebol","R":0.109 if beach else 0.101,
		"min":36 if beach else 40,"run":4.6 if beach else 5.15,"sprint":6.1 if beach else 7.3,
		"chute":21.5 if beach else 23.0,"alcance":17.2 if beach else 13.8,"gk":2.0,
		"defesa":0.73 if beach else 0.83,"cam":[9.0,12.5,36.0]},true)
	return cfg


static func arena(w: Node3D, x: float, z: float, beach: bool) -> Sand:
	var sand: Sand
	if beach:
		Stage.sky(w,"tarde",39.0)
		sand = Sand.make(w,Rect2(-x-2.0,-z-2.0,x*2.0+4.0,z*2.0+4.0),0.0,76.0,645,{"res":0.047})
		Praia.make(w,{"livre":Vector2(x+10.0,z+9.0),"sd":11})
		for d: float in [-1.0,1.0]:
			Stage.stand(w,Vector3(d*(x+5.4),0,d*(z+4.0)),Vector3(d*(x+5.4),0,-d*(z+4.0)),10,{"seed":5 if d>0 else 7})
			for end: float in [-1.0,1.0]:
				PropsJogo.corner_flag(w,Vector3(d*x,0,end*z),Color("#f6b328"),1.45,0.0)
				PropsJogo.corner_flag(w,Vector3(d*(x+0.65),0,end*(z-9.0)),Color("#ef3944"),1.45,0.0)
		Stage.stand(w,Vector3(x+4,0,-z-5),Vector3(-x-4,0,-z-5),6)
		preload("res://scripts/venue/perimeter.gd").back(w,x+4,z+5.0,6)
		Stage.lines(w,[["r",-x,-z,x,z]],0.10,Color("#254eb2"),0.036)
	else:
		Stage.sky(w,"interno",39.0)
		Stage.arena(w,x+5.3,z+4.8,13,{"seat":Color("#175479"),"seat2":Color("#e05b35")})
		# assoalho de madeira com a sobra tingida, como nas finais de futsal
		QuadraBasquete._piso(Stage.ground(w,"madeira",Vector2(2*x+10.6,2*z+9.6),Vector3(0,-0.01,0),{"col":Color("#143a5e"),"col2":Color("#10304f"),"verniz":0.85}))
		QuadraBasquete._piso(Stage.ground(w,"madeira",Vector2(2*x,2*z),Vector3.ZERO,{"col":Color("#d9ab76"),"col2":Color("#b98851"),"verniz":0.85}))
		QuadraBasquete.letreiro(w,x,z,1.7,1.0)
		QuadraBasquete.luz_depois(w)
		w.mascotes_em(Vector3(x + 3.4, 0, -z - 1.6), Vector3(0, 0, -z * 0.4))
		var lines: Array = [["r",-x,-z,x,z],["l",-x,0,x,0],["c",0,0,3.0,0,360]]
		for d: float in [-1.0,1.0]:
			var arc: PackedVector2Array = w._half_disc(d,6.0)
			QuadraBasquete._piso(Stage.patch(w,"madeira",arc,0.003,{"col":Color("#1a4f7e"),"col2":Color("#164570"),"verniz":0.85}))
			for i in arc.size()-1:
				lines.append(["l",arc[i].x,arc[i].y,arc[i+1].x,arc[i+1].y])
			for dist: float in [6.0,10.0]:
				lines.append(["c",0,d*(z-dist),0.085,0,360])
		Stage.lines(w,lines,0.08,Color.WHITE,0.013)
	for d: float in [-1.0,1.0]:
		Stage.boards(w,Vector3(-d*(x+2.5),0,-d*(z+3.8)),Vector3(d*(x+2.5),0,-d*(z+3.8)),0.9,1 if d>0 else 2)
		if Sport.draw_anim:
			PropsQuadra.team_bench(w,Props.xf(Vector3(-x-3.7,0,d*8.0),90),6.0,Color("#175479"),510+int(d),false)
	if Sport.draw_anim:
		Props.officials(w,Props.xf(Vector3(-x-3.7,0,0),90),3.6,{"mon":2})
		Props.camera_crew(w,Props.facing(Vector3(x+3.5,0,z*0.47),Vector3.ZERO),1.6)
	return sand
