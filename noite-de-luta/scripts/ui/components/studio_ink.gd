extends RefCounted
## A foto usa os mesmos desenhos e o mesmo lado do corpo da pesagem.
## Os pontos são locais, antes da inclinação, da escala corporal e da luz.
## Centro X, centro Y e meias extensões relativos ao eixo cervical.
const FRONT := {
	"pec": Vector4(67,138,48,46), "chest": Vector4(0,135,113,50),
	"clav": Vector4(65,74,45,13), "sternum": Vector4(0,150,27,58),
	"flank": Vector4(90,288,25,49), "belly": Vector4(0,300,62,42), "neck": Vector4(34,37,14,19),
}
const ARM := {
	"delt": Vector4(182,129,34,49), "sleeve": Vector4(196,172,41,99),
	"forearm": Vector4(224,378,29,75),
}


static func make(spec: Dictionary, plate: int, prize: bool, side: float) -> Texture2D:
	var face := FaceGen.features(int(spec.look.get("semente",spec.seed)),int(spec.look.get("base_visual",spec.eth)),spec.age,spec.look)
	return raster(face,plate,prize,side)


static func raster(face: Dictionary, plate: int, prize: bool, side: float) -> Texture2D:
	var img := raster_image(face, plate, prize, side)
	return ImageTexture.create_from_image(img) if img != null else null


## No retrato da lista o busto termina acima do abdômen. Processar
## apenas esse trecho na tarefa de fundo, antes de criar a textura.
static func raster_image(face: Dictionary, plate: int, prize: bool, side: float, bust := false) -> Image:
	var dark := clampf(float(face.get("skin_i",3.0))/9.0,0.0,1.0)
	var image: Image
	for pc: Dictionary in RigInk.for_face(face):
		var zone := String(pc.z)
		if bust and zone in ["forearm", "flank", "belly"]:
			continue
		var sx := float(pc.get("sx",1.0))
		var box: Vector4
		var angle := 0.0
		if ARM.has(zone):
			# O braço que carrega o cinto tem o ombro coberto. Os
			# antebraços passam na frente do corpo durante a guarda.
			if prize:
				if zone != "forearm":
					continue
				if sx*side < 0.0:
					box = Vector4(219,243,26,47)
					angle = -sx*0.38
				else:
					box = Vector4(207,302,29,42)
					angle = -sx*1.54
			elif zone == "forearm" and plate != 1:
				if plate == 2:
					# Braços cruzados. A mão repousa sobre o outro bíceps.
					box = Vector4(90,245 if sx*side>0 else 278,26,64)
					angle = -sx*1.36
				elif plate == 0:
					box = Vector4(187,249,27,58)
					angle = -sx*0.60
				else:
					box = Vector4(186,313,28,44)
					angle = -sx*1.41
			else:
				box = ARM[zone]
				if plate == 0 or plate == 2:
					box = Vector4(179,130,23,44) if plate == 0 else Vector4(187,118,37,43)
				angle = -sx * (0.07 if zone == "forearm" else 0.32)
			if face.fem:
				box.x -= 12.0
				box.z *= 0.83
		elif FRONT.has(zone):
			if (face.fem and zone in InkStudio.COVERED) or (zone in ["flank", "belly"] and (prize or plate > 1)):
				continue
			box = FRONT[zone]
			if zone == "clav":
				angle = sx*0.13
				if face.fem:
					box = Vector4(68,55,31,8)
			if zone == "flank" and face.fem:
				box = Vector4(79,346,20,29)
			if zone == "belly":
				if pc.m in ["script", "blackletter", "roman"]:
					box.w = 19.0
				if face.fem:
					box = Vector4(0,box.y + 38.0,47,box.w * 0.7)
			if zone == "chest" and pc.m not in InkStudio.TALL:
				box.w = 23.0
			if plate == 2 and not prize and zone in ["pec","chest","sternum"]:
				box.y = minf(box.y,117.0)
				box.w *= 0.74
		else:
			continue
		var prep := RigInk.prepare(RigInk.motif(pc),float(pc.get("fade",0.2)),dark)
		if prep.is_empty():
			continue
		var size := Vector2(box.z/maxf(0.1,prep.hw),box.w)*clampf(float(pc.get("scale",1.0)),0.55,1.15)
		var art := RigInk.bake(prep, maxf(size.y*1.45,13.0),zone)
		if art.is_empty():
			continue
		if image == null:
			image = Image.create(512,288 if bust else 512,false,Image.FORMAT_RGB8)
			image.fill(Color.WHITE)
		var points: PackedVector2Array = art.p
		var colors: PackedColorArray = art.m
		for i in points.size():
			points[i] = Vector2(256.0+box.x*sx,box.y)+(points[i]*size).rotated(angle)
		for i in range(2,points.size()):
			RigInk.paint_triangle(image,0,points[i-2],points[i-1],points[i],colors[i-2],colors[i-1],colors[i],false)
	if image == null:
		return null
	if bust:
		image.resize(256,144,Image.INTERPOLATE_BILINEAR)
	image.generate_mipmaps()
	return image
