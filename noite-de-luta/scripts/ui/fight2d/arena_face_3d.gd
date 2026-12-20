extends "res://scripts/ui/fight2d/athlete_detail_3d.gd"
## Superfícies móveis para a luta. A sala de fotos usa suas próprias
## malhas. As medidas e cores vêm da mesma ficha de aparência.
const CORNEA := preload("res://scripts/ui/fight2d/arena_eye.gdshader")


static func cornea(r: Rig2D, side: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = CORNEA
	var other := int(r.face.get("hetero",0)) == 1 and side == float(r.face.get("hetero_side",-1.0))
	var iris: Color = r.face.get("eye_b",r.eye_col) if other else r.eye_col
	var inner: Color = r.face.get("eye_in",iris)
	inner = iris.lerp(inner,clampf(float(r.face.get("eye_ring",0.0)),0.0,1.0))
	var ring := clampf(float(r.face.get("limbal",0.56)),0.12,1.0)
	var size := clampf(.032+.019*(float(r.face.get("eye_w",.23))-.23),.029,.034)
	mat.set_shader_parameter("profile",Vector4(side,size,ring,float(r.face.get("lash_heavy",0.0))))
	mat.set_shader_parameter("iris",iris)
	mat.set_shader_parameter("inner",inner)
	mat.set_shader_parameter("lashes",r.hair.lerp(Color("#2B1213"),.59))
	mat.set_shader_parameter("complexion",Body3D.skin_tone(r.skin))
	return mat


## A córnea, a pálpebra superior e a bolsa inferior têm anéis separados.
## A pálpebra superior cobre três quartos da abertura no piscar.
func eye(r: Rig2D, side: float) -> ArrayMesh:
	var half := clampf(float(r.face.get("eye_w",.23))*.309,.058,.080)
	var aperture := clampf(float(r.face.get("eye_h",.108))*.239,.0178,.027)
	var tilt := clampf(float(r.face.get("eye_tilt",0.))*.14,-.007,.009)+.003
	var cover := float(r.face.get("hooded",false))
	var crease := .043-.006*cover-.004*float(r.face.get("monolid",false))
	var states := []
	for shut in 2:
		var uv := PackedVector2Array()
		for band in 3:
			var rows := 6 if band==0 else 5
			for i in rows:
				var t := float(i)/(rows-1)
				for j in 19:
					var u := (j-9.0)/9.0
					var arc := pow(maxf(.0,1.-u*u),.78)
					var top := aperture*arc*(.839-.108*cover-.085*u)
					var bottom := -aperture*arc*(.822+.089*u)
					if shut:
						bottom *= .54
						top = bottom+.00034*arc
					var y := lerpf(bottom,top,t)
					var x := .009*arc-.017*u*u-.006*u
					if band==1:
						y = lerpf(top,crease*arc,t)
						x += t*(.017*arc-.012*u)-.043*t*t*t
					elif band==2:
						y = bottom-t*.024*arc
						x -= t*(.023+.009*u)
					else:
						x += .0034*sin(t*PI)*arc
					_grid_vertex(Vector3(x,y+tilt*u,u*side*half),Color.WHITE,19,i,j)
					uv.append(Vector2(u,2.*band+t))
		var surface := _surface(Vector3.RIGHT)
		surface[Mesh.ARRAY_TEX_UV] = uv
		states.append(surface)
	return _morph(states[0],states[1])


## O arco do cupido, a linha de oclusão e o lábio inferior têm volumes
## separados. Quando o maxilar baixa aparece a borda do protetor bucal.
func mouth(r: Rig2D) -> ArrayMesh:
	var skin := Body3D.skin_tone(r.skin)
	var lip := skin.lerp(Color("#963C3D"),.39 if r.fem else .263)
	var tint: Color = r.face.get("lip_tint",lip)
	lip = lip.lerp(tint,float(r.face.get("lip_tint_k",0.))*.86)
	var gloss := float(r.face.get("lip_gloss",0.))
	var asym := clampf(float(r.face.get("lip_asym",0.)),-.068,.068)
	var bow := clampf(float(r.face.get("bow",.57)),.0,1.)
	var corners := clampf(float(r.face.get("corner",0.))*.028,-.011,.011)
	var half := clampf(float(r.face.get("mouth_w",.314))*.447,.122,.161)
	var low := clampf(float(r.face.get("lip_l",.06))*.521,.021,.04)
	var high := clampf(float(r.face.get("lip_u",.05))*.512,.017,.034)
	var skull := clampf(float(r.face.get("fw",.22))/maxf(.1,float(r.face.get("fh",.29)))/.822,.873,1.065)
	var slope := clampf(.029*pow(half/(.136*skull),2),.021,.051)
	var states := []
	for opened in 2:
		for i in 13:
			for j in 23:
				var u := (j-11.)/11.
				var k := 1.-u*u
				var weight := pow(k,.72)
				var cupid := (.0018+.005*bow)*cos(8.5*u)*k
				var y := (corners-.006)*u*u+.044*asym*sin(3.*u)
				var x := -slope*u*u-.011*pow(u,8)
				var ink := lip
				var gap := (.00172+opened*.034)*k
				match i:
					0:
						y -= 1.29*low*weight+gap
						x -= .014
						ink = skin.darkened(.28)
					1:
						y -= low*weight+gap
						x += .004*k
						ink = lip.darkened(.23)
					2,3:
						y -= low*weight*(.571 if i==2 else .35)+gap
						x += (.017 if i==2 else .015)*k
						ink = lip.lightened(.052+(.086+.13*gloss)*k if i==2 else .029)
					4:
						y -= gap+.004*weight
						x += .008*k
						ink = lip.darkened(.24)
					5,6:
						y += -gap if i==5 else .14*gap
						x += .006*k
						ink = Color("#261317")
					7,8:
						y += gap*(.145 if i==7 else .145+.283*opened)
						x += .006*k
						ink = Color("#433034").lerp(Color("#917C6E"),1.-smoothstep(.38,.7,absf(u)))
					9:
						y += .486*gap+.001*weight
						x += .007*k
						ink = lip.darkened(.51)
					10:
						y += .53*gap+high*weight*.496-cupid*.47
						x += .016*k
						ink = lip.darkened(.263)
					11:
						y += .59*gap+high*weight*.935-cupid
						x += .011*k
						ink = lip.darkened(.076)
					12:
						y += .61*gap+high*weight*1.21-cupid
						x -= .012
						ink = skin.darkened(.083)
				ink = ink.darkened(.161*absf(u)+.203*pow(absf(u),6))
				_grid_vertex(Vector3(x,y,half*u),ink,23,i,j)
		states.append(_surface(Vector3.RIGHT))
	return _morph(states[0],states[1])
