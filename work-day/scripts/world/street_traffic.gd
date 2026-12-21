extends Node3D
## Fluxo contínuo em cada mão. Espaço livre é medido a partir do para-choque
## inclusive na emenda da volta, evitando colisões quando a fila para na faixa.

const SPAN := 78.0
const TYRE := 0.31
var _cars: Array[Dictionary] = []
var _paint := Mats.surface({"p":"liso","a":"#ffffff","r":0.3,"m":0.18})
var _dark := Mats.surface("plastico_preto")


func build() -> void:
	var wheel := MeshBatch.new()
	wheel.cyl(Transform3D(Basis(Vector3.RIGHT,PI/2),Vector3(0,0,-0.09)),TYRE,TYRE,0.18,_dark,Color.WHITE,16)
	wheel.cyl(Transform3D(Basis(Vector3.RIGHT,PI/2),Vector3(0,0,-0.098)),0.194,0.194,0.196,Mats.surface("inox"),Color.WHITE,12)
	for i in 3:
		wheel.box(Transform3D(Basis(Vector3.BACK,i*PI/3),Vector3.ZERO),Vector3(0.32,0.056,0.208),_dark)
	var rim := wheel.commit()
	for i in 8:
		var direction := -1 if i < 4 else 1
		var color := Color(["d1e2d9","a83c29","22657a","f1bd42","c3cad7","274258","d28864","5c7257"][i]).srgb_to_linear()
		var car := MeshInstance3D.new()
		car.mesh = _body(color,i%3 == 0)
		car.rotation.y = PI if direction < 0 else 0.0
		car.position = Vector3(-13.0+i%4*19.5+(9.5 if direction > 0 else 0.0),-0.06,16+direction*1.48)
		add_child(car)
		var wheels: Array[MeshInstance3D] = []
		for dx: float in [-1.21,1.21]:
			for dz: float in [-0.815,0.815]:
				var tyre := MeshInstance3D.new()
				tyre.mesh = rim
				tyre.position = Vector3(dx,TYRE,dz)
				car.add_child(tyre)
				wheels.append(tyre)
		_cars.append({"node": car, "dir":direction, "wheels":wheels, "speed":6.0, "cruise":5.9+i%4*0.21})


func _body(color: Color, hatch: bool) -> ArrayMesh:
	var mb := MeshBatch.new()
	var glass := Mats.surface("vidro_escuro")
	var back := -1.72 if hatch else -1.21
	var roof := 1.58 if hatch else 1.42
	var body := PackedVector2Array([Vector2(-1.99,0.26),Vector2(1.98,0.26),Vector2(2,0.67),Vector2(1.79,0.86),Vector2(1,0.92),Vector2(0.31,roof),Vector2(back+0.31,roof),Vector2(back,0.95),Vector2(-1.98,0.86)])
	mb.extrude(Transform3D.IDENTITY,body,1.66,_paint,color,0.055)
	for pane: PackedVector2Array in [
		PackedVector2Array([Vector2(back+0.11,0.96),Vector2(-0.27,0.96),Vector2(-0.27,roof-0.09),Vector2(back+0.4,roof-0.09)]),
		PackedVector2Array([Vector2(-0.18,0.96),Vector2(0.86,0.96),Vector2(0.26,roof-0.09),Vector2(-0.18,roof-0.09)])]:
		mb.extrude(Transform3D.IDENTITY,pane,1.674,glass,Color.WHITE)
	var slope := Vector3(-0.69,roof-0.92,0)
	mb.box(Transform3D(Basis(Vector3.BACK,-atan2(slope.y,0.69)),Vector3(0.66,(roof+0.92)*0.5+0.012,0)),Vector3(slope.length()-0.06,0.04,1.49),glass)
	for s: int in [-1,1]:
		mb.box_at(Vector3(1.985,0.61,0.58*s),Vector3(0.08,0.17,0.41),Mats.emissive(Color("ffe59f"),1.62))
		mb.box_at(Vector3(-1.98,0.64,0.56*s),Vector3(0.09,0.22,0.46),Mats.emissive(Color("da2e1a"),0.8))
		mb.box_at(Vector3(0.74,0.98,0.92*s),Vector3(0.18,0.12,0.23),_paint,color)
		mb.box_at(Vector3(s*1.99,0.37,0),Vector3(0.11,0.13,1.52),_dark)
		mb.box_at(Vector3(s*2.055,0.41,0),Vector3(0.014,0.13,0.52),_paint)
	mb.box_at(Vector3(2,0.65,0),Vector3(0.036,0.19,0.61),_dark)
	return mb.commit()


func advance(dt: float, boss: Vector3) -> void:
	for c in _cars:
		var car: MeshInstance3D = c.node
		var x := car.position.x
		var dir: int = c.dir
		var gap := INF
		for other in _cars:
			if other.dir == dir and other.node != car:
				gap = minf(gap,fposmod((other.node.position.x-x)*dir,SPAN)-5.0)
		if boss.z > 11.4 and boss.z < 20.6:
			var left := (boss.x-x)*dir
			if left > 2.6:
				gap = minf(gap,left-3.8)
		var target := minf(c.cruise,sqrt(9.0*maxf(0,gap)))
		c.speed = move_toward(c.speed,target,dt*5.2)
		var travel := minf(c.speed*dt,maxf(0,gap))
		car.position.x = fposmod(x+travel*dir+18,SPAN)-18
		for wheel: MeshInstance3D in c.wheels:
			wheel.rotation.z -= travel/TYRE


func crossing_clear(p: Vector3) -> bool:
	if (p.z >= 12.2 and p.z <= 12.92) or (p.z >= 19.08 and p.z <= 19.8):
		for c in _cars:
			if absf(c.node.position.x-p.x) <= 2.6:
				return false
	return true
