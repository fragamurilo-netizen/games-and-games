extends RefCounted
## A entrada é o sinal da câmera 3D já revelado pelo AgX. O atlas tem
## SIZE fatias de azul, com vermelho na horizontal e verde na vertical.
## A mesma tabela serve a todas as lutas. A lente não toca no placar.
const SIZE := 33
const LUMA := Vector3(.2126,.7152,.0722)
static var _table: ImageTexture
var _look := Vector3.ZERO
var _ready := false


static func develop(rgb: Vector3) -> Vector3:
	var y := rgb.dot(LUMA)
	var top := maxf(rgb.x,maxf(rgb.y,rgb.z))
	var bottom := minf(rgb.x,minf(rgb.y,rgb.z))
	var range_k := top-bottom
	var c := rgb-Vector3.ONE*y
	# Curva de exposição comum. Distinguir o preto do cabelo do fundo,
	# abrir o meio-tom e guardar espaço para o painel refletido no suor.
	var toe := 1.-smoothstep(.0,.20,y)
	var high := smoothstep(.72,1.,y)
	var light := y + .014*toe + .52*y*(y-.255)*(1.-y) - .037*high
	# A luz das arquibancadas é fria. O branco da lona e a luz que bate
	# de frente no rosto ficam próximos do neutro. As duas correções
	# têm luminância próxima de zero para não somar exposição.
	var shade := smoothstep(.016,.16,y)*(1.-smoothstep(.17,.50,y))
	var panel := smoothstep(.38,.69,y)*(1.-high)
	var cast := Vector3(-.002,.0005,.004)*shade + Vector3(.008,-.001,-.012)*panel
	# Separar tons terrosos das fitas vermelhas. Em amarelo e laranja,
	# preservar o vermelho natural em vez de tingir a sombra de verde.
	var warm := smoothstep(.008,.125,rgb.x-rgb.y) * smoothstep(-.011,.07,rgb.y-rgb.z)
	var skin := warm*(1.-smoothstep(.28,.62,range_k))
	var cool := smoothstep(.016,.17,rgb.z-rgb.x)
	var pure := smoothstep(.20,.62,range_k)
	var sat := 1.02 - .12*toe - .085*high - .20*cool*shade + .043*pure
	c *= lerpf(sat,.974,skin)
	c += cast*(1.-.85*skin)*(1.-.80*pure)
	# Ao chegar ao limite de um canal, cabem menos cores. Comprimir
	# os três em torno do cinza evita amarelar a luz ou perder a matiz
	# de um calção vermelho quando uma dobra pega o refletor.
	var ratio := maxf(maxf(c.x,maxf(c.y,c.z))/(1.-light),-minf(c.x,minf(c.y,c.z))/light)
	if ratio > .83:
		c *= (1.-.17/(1.+(ratio-.83)/.17))/ratio
	return Vector3.ONE*light + c


static func atlas() -> ImageTexture:
	if _table == null:
		var img := Image.create(SIZE*SIZE,SIZE,false,Image.FORMAT_RGB8)
		for b in SIZE:
			for g in SIZE:
				for r in SIZE:
					var signal_rgb := develop(Vector3(r,g,b)/float(SIZE-1))
					img.set_pixel(b*SIZE+r,g,Color(signal_rgb.x,signal_rgb.y,signal_rgb.z))
		_table = ImageTexture.create_from_image(img)
	return _table


func bind(material: ShaderMaterial) -> void:
	material.set_shader_parameter(&"palette",atlas())
	material.set_shader_parameter(&"steps",float(SIZE))
	_ready = false


## X abre as sombras do corredor, Y protege a lona nos planos altos,
## Z dá contraste à reprise. A câmera pode entrar no meio de um lance.
static func target(scene: String, replay: bool, down: float) -> Vector3:
	var entry := scene in ["entrada","chegada","arena","revista"]
	return Vector3(1. if entry else 0.,0. if entry else smoothstep(.19,.78,down),1. if replay else 0.)


func step(material: ShaderMaterial, scene: String, replay: bool, down: float, cut: bool, dt: float) -> void:
	var next := target(scene,replay,down)
	if _ready and _look.is_equal_approx(next):
		return
	_look = next if cut or not _ready else _look.lerp(next,1.-exp(-dt*5.6))
	if _look.distance_squared_to(next)<.000001:
		_look = next
	material.set_shader_parameter(&"shot",_look)
	_ready = true
