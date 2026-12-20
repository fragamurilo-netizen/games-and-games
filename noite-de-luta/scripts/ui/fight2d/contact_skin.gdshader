shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
#include "fight_ink.gdshaderinc"
#include "cloth_motion.gdshaderinc"

// CUSTOM0 traz a posição antes da deformação pelo esqueleto. Uma marca
// permanece na mesma parte da pele quando o osso gira ou a câmera muda.
uniform sampler2D detail : source_color, filter_linear_mipmap;
uniform bool title = false;
uniform vec4 thread : source_color;
uniform float print_length = 0.;
uniform float print_width = .8;
uniform sampler2D print_map : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform vec4 embroidery : source_color = vec4(1.);
uniform bool staff = false;
uniform bool spare = false;
uniform vec4 size_ref; // escala, altura do crânio, joelho e tornozelo
uniform vec4 features; // órbita, largura da cabeça, nariz e boca
uniform vec4 face_marks;
uniform vec4 body_marks; // costela, coxa, panturrilha e antebraço
uniform vec4 sites;
uniform vec4 flow;
uniform vec4 wet; // suor, fase, sangue de contato, inchaço
uniform vec4 pose = vec4(1.,1.,0.,0.); // lado próximo, perna da frente, flash e tintura das lesões
uniform vec4 pressure_at;
// Centros reais da guarda no espaço da malha já articulada.
uniform vec3 fist_a;
uniform vec3 fist_b;
varying float guard_shade;
uniform vec4 trace[4]; // deslocamentos de cada canal, fresco e seco
varying vec3 rest;
varying float pressure_wave;

float spot(vec2 q, vec2 radius) {
	vec2 xy = q / radius;
	return exp2(-1.67 * dot(xy, xy));
}

void vertex() {
	rest = CUSTOM0.xyz / size_ref.x;
	guard_shade = 0.;
	if (!studio && !staff && rest.y > .65 && UV.y < 1. && (UV.y < .54 || rest.y > size_ref.y-.54)) {
		// A sombra viaja do peito para a órbita ao fechar a guarda.
		// Distância por vértice, sem segundo mapa de sombras no celular.
		vec3 da = (fist_a - VERTEX) / size_ref.x;
		vec3 db = (fist_b - VERTEX) / size_ref.x;
		float occ_a = max(0., dot(NORMAL,da)+.12)*exp2(-3.37*dot(da,da));
		float occ_b = max(0., dot(NORMAL,db)+.12)*exp2(-3.37*dot(db,db));
		guard_shade = min(.275,.72*(occ_a+occ_b));
	}
	VERTEX = drape(VERTEX,NORMAL,UV,CUSTOM0.xyz,COLOR.a);
	pressure_wave = 0.;
	if (abs(pressure_at.w) > .001) {
		vec3 offset = rest - pressure_at.xyz;
		pressure_wave = exp2(-15.*dot(offset,offset)) * pressure_at.w;
		VERTEX -= NORMAL * pressure_wave * .031 * size_ref.x;
	}
	vec3 p = rest - vec3(0., size_ref.y, 0.);
	if (p.x > .075 && abs(p.y) < .33 && wet.w > .001) {
		// Volume na pálpebra inferior e na crista da maçã. A normal
		// da malha guia o deslocamento com o rosto já articulado.
		float side = p.z * pose.x / features.y;
		vec2 eye = vec2(side-.17, p.y-features.x);
		float swelling = .027*spot(eye + vec2(-.015,.066), vec2(.13,.055))
			+ .013*spot(eye - vec2(.02,.066), vec2(.141,.04));
		VERTEX += NORMAL * swelling * wet.w * size_ref.x;
	}
}

float grain(vec3 p) {
	vec3 q = fract(p * vec3(.1031,.1030,.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float trail(vec2 uv, vec2 line, float width) {
	float d = dot(line,line);
	if (d < .00002) return 0.;
	float s = clamp(dot(uv,line)/d, 0., 1.);
	vec2 p = uv-line*s;
	vec2 perp = vec2(line.y,-line.x)*inversesqrt(d);
	float offset = sin(uv.y*42.)*.006 + sin(uv.y*19.-1.41)*.009;
	p -= perp * offset * s;
	float r = width * (.83-.37*s + .61*smoothstep(.916,1.,s) + .13*cos(uv.y*67.));
	return 1.-smoothstep(.4*r,r+.004,length(p));
}

// O pulso do uniforme e a coroa do campeão acompanham a coxa e
// continuam nítidos em perspectiva. O contorno se integra ao tecido.
vec3 patch(vec3 cloth, vec2 pt, float aa) {
	vec2 q = abs(pt);
	float shield = max(max(q.x+.078*pt.y-.842,-pt.y-.79),
		max(pt.y+.586*q.x-.984,pt.y+1.829*q.x-1.729));
	float border = 1.-smoothstep(.023,.137+aa,abs(shield));
	float sign_d = abs(pt.y);
	if (title) {
		float crest = max(-.182,-.421+1.44*q.x);
		float crown = min(crest,.28-.95*q.x);
		sign_d = max(max(crown-pt.y,pt.y-.173),q.x+.194*pt.y-.469);
	} else {
		float pulse = smoothstep(-.401,-.143,pt.x)-1.89*smoothstep(-.143,.085,pt.x)+.89*smoothstep(.085,.323,pt.x);
		sign_d = abs(pt.y+.386*pulse)-.041;
	}
	float symbol = (1.-smoothstep(.014,.101+aa,sign_d))*(1.-smoothstep(.593,.724+aa,q.x));
	return mix(cloth,embroidery.rgb,clamp(max(border,symbol),0.,1.));
}

void fragment() {
	vec2 seam = (UV-vec2(0.,3.))/.127;
	vec2 cloth_pixel = fwidth(UV);
	float aa = clamp(3.62*cloth_pixel.y,.011,.286);
	// Distância entre amostras em unidades da malha, antes da pose.
	vec3 scale = fwidth(rest);
	float pixel = max(scale.x,max(scale.y,scale.z));
	float close_up = 1.-smoothstep(.006,.026,pixel);
	vec4 map = texture(detail,vec2(UV.x,min(UV.y,.98)));
	vec3 base = map.rgb*COLOR.rgb;
	// A textura anatômica já descreve os sulcos. A diferença entre
	// vizinhos separa o lado iluminado do rebaixo enquanto o corpo gira.
	float groove = dot(map.rgb,vec3(.24,.64,.12));
	float relief = clamp(-.46*dFdy(groove)-.26*dFdx(groove),-.082,.078);
	if (UV.y>1.5) {
		base = COLOR.rgb;
		if (print_length > .0 && !staff) {
			// A peça curva-se sobre a coxa e compartilha a dobra do calção.
			float angle = mod(UV.x / .447 + .965 + PI,TAU) - PI;
			float t = .682 + (UV.y - 3.)/print_length;
			// O encaixe no alto parte do cós compartilhado. A mesma
			// coordenada antes da pose mantém a estampa reta nas duas pernas.
			float u = abs(rest.z) / print_width;
			u += .032*sin(2.*angle)*smoothstep(.18,.9,t);
			float v = (t+.25)*.8;
			float k = texture(print_map,vec2(u,v)).r;
			float front = 1.-smoothstep(1.51,1.89,abs(angle));
			base = mix(base,thread.rgb,k*front);
		}
		// Dobras de tensão do gancho até a lateral e duas costuras
		// estreitas. Desaparecem antes de virarem ruído na vista geral.
		if (!spare) {
			float guide = abs(UV.x-.271);
			float run = 1.-smoothstep(.007,.022+cloth_pixel.x,abs(guide-.069));
			float edge = 1.-smoothstep(.001,.007+cloth_pixel.x,abs(guide-.074));
			float stitch = run*(1.-smoothstep(.012,.065,cloth_pixel.x));
			vec4 flow_hem = rest.z>0. ? cloth_a : cloth_b;
			float tilt = 8.3*flow_hem.x+11.*flow_hem.y+7.5*flow_hem.w;
			float fold = UV.y*29.+UV.x*12.+2.4*sin(11.*UV.x+7.9*UV.y+tilt*.38)+tilt;
			float wave = sin(fold)*(.47+.49*cos(17.*UV.x-3.*UV.y));
			float relief = wave*(1.-smoothstep(.025,.081,cloth_pixel.y));
			base *= 1.-.26*stitch+.109*relief;
			base += vec3(.112,.108,.097)*edge*stitch;
			base += vec3(.031,.032,.044)*max(relief,0.);
		}
		if (abs(seam.x)<1.38 && abs(seam.y)<1.38) {
			base = patch(base,seam,aa);
		}
	}
	vec3 p = rest;
	float scalp = p.y - size_ref.y;
	float grain_v = grain(floor(p * 133.));
	float noise = .956 + grain_v * .054;
	if (!spare) {
		noise += .067*sin(54.0*p.y + 2.13*sin(48.*p.x))*sin(62.*p.z - 3.371*cos(p.y*23.));
	}
	float bruise = 0.;
	float stain = 0.;
	float fresh = 0.;
	float skin = 1.;
	float hair = 1.-smoothstep(.24,.496,COLOR.a);
	if (!spare && !studio && hair>.0 && close_up>.0) {
		// Fios na direção do penteado e da barba, ancorados ao crânio.
		float axis = p.z*1.097-.86*p.x+scalp*(scalp<-.06 ? -.18 : .42);
		float tuft = axis*36.+sin(17.*p.x+scalp*11.);
		float strand = 1.-smoothstep(.18,.61,abs(sin(3.*tuft+1.38*sin(tuft))));
		base = base*(1.-strand*.204*close_up)+.034*close_up*hair*strand;
	}
	float flesh = smoothstep(.716,.935,COLOR.a);
	if (staff) {
		// Camisa, calça e luva de procedimento também usam o texel branco.
		// Evitar a luz avermelhada e o brilho da pele nesses tecidos.
		flesh *= smoothstep(.018,.095,base.r-base.b);
	}
	if (scalp > -.54) {
		vec2 q = vec2(p.z*pose.x/features.y, scalp);
		// A órbita, o nariz e o lábio têm alturas próprias.
		vec2 eye = q - vec2(.168, features.x);
		float front = smoothstep(.025,.206,p.x);
		skin = front * (1. - smoothstep(.26,.397,scalp));
		float orbit = spot(eye + vec2(0.,.039), vec2(.146,.085)) * (face_marks.x + wet.w*.27);
		float cheek = spot(eye + vec2(-.053,.131), vec2(.125,.077)) * face_marks.y;
		float nose = spot(q-vec2(0.,features.z+.05),vec2(.096,.112))*face_marks.z;
		float lip = spot(q-vec2(.029,features.w),vec2(.14,.079))*face_marks.w;
		bruise = front * (orbit + cheek + nose + lip);
		if (dot(sites,vec4(1.)) > 0. && front > 0.) {
			for (int i=0; i<4; i++) {
				if (sites[i] < .001) continue;
				vec2 anchor = vec2(.213,features.x+.091);
				if (i==1) anchor = vec2(.242,features.x-.104);
				if (i==2) anchor = vec2(.04,features.z-.024);
				if (i==3) anchor = vec2(.089,features.w-.015);
				vec2 d = q-anchor;
				float size = smoothstep(0.,.36,sites[i]);
				float moist = smoothstep(0.,.47,flow[i]);
				vec2 wound = vec2(d.x,d.y-d.x*.24);
				float cut = spot(wound,vec2(.026+.041*size,.009+.01*size));
				bruise += .55*size*spot(wound,vec2(.097,.042));
				float amount = (.39+.54*size)*pose.w;
				float width = (.005+.005*moist+.004*size)*pose.w;
				vec2 move = vec2(-.32,.47);
				// Desvia na borda da órbita antes de alcançar a maçã.
				if (i==0) d.x -= .029*spot(vec2(0.,d.y+.111),vec2(1.,.092));
				if (i==1) d.x += .027*smoothstep(0.,.225,-d.y);
				if (i==2) d.x -= .017*smoothstep(0.,.14,-d.y);
				float blood = cut*amount;
				if (pose.w > .95) {
					float channel = trail(d, trace[i].xy*move,width);
					float wash = trail(d, trace[i].xy*move,width*2.4);
					blood = max(blood,(channel*.8 + wash*.2)*(.38+.56*moist));
					base += vec3(.073,.017,.014)*channel*moist*noise;
					blood = max(blood,.57*trail(d,trace[i].zw*move,width*1.34));
				}
				stain = max(stain,blood*front);
				fresh = max(fresh,blood*moist*front);
			}
		}
	} else if (UV.y >= .76 && UV.y < .949) {
		// O peso vai para a perna da frente. Os golpes na coxa e
		// na panturrilha respeitam seus próprios contadores.
		float side = p.z*pose.y;
		vec2 axis = vec2(side-.506,p.y);
		float thigh = spot(axis-vec2(0.,size_ref.z*.688),vec2(.261,.448));
		float calf = spot(axis-vec2(0.,mix(size_ref.z,size_ref.w,.397)),vec2(.193,.426));
		bruise = (thigh*body_marks.y+calf*body_marks.z) * smoothstep(-.048,.127,p.x+.179);
	} else if (UV.y >= .54 && UV.y < .739) {
		bruise = body_marks.w*.62*spot(vec2(0.,p.y-.36),vec2(1.,.436));
	} else if (UV.y < .53) {
		float x = p.z*pose.x;
		bruise = body_marks.x * spot(vec2(x-.38,p.y-1.12+.34*x),vec2(.43,.37)) * smoothstep(-.21,.19,p.x);
		if (wet.z > .01) {
			float transfer = spot(vec2(x+.29,p.y-1.67-.42*x),vec2(.284,.135));
			stain = smoothstep(.13,.62,wet.z*transfer*(.5+grain_v))*smoothstep(.06,.31,p.x);
		}
	} else {
		skin = 0.;
	}
	skin *= flesh;
	float pressure = clamp(bruise*noise*.917,0.,1.)*flesh;
	// A vermelhidão inicial varia com o tom da pele e a congestão
	// evolui do centro para fora. A luz continua reagindo à pele.
	vec3 flush = base * vec3(1.017,.526,.465) + vec3(.036,.004,.008);
	vec3 plum = base * vec3(.488,.249,.391) + vec3(.046,.011,.049);
	base = mix(base, mix(flush,plum,smoothstep(.21,.947,pressure)),(.82*smoothstep(0.,.95,pressure)));
	base = mix(base,mix(vec3(.211,.022,.033),vec3(.428,.032,.051),fresh),clamp(stain*noise*1.25,0.,1.));
	// Reflexo úmido em pequenas ilhas sobre o filme de suor.
	float humidity = wet.x*skin*(.56+.44*smoothstep(-1.3,1.63,p.y));
	float drop = 0.;
	float pore = grain_v-.5;
	if (!studio && !spare && skin>.0) {
		// O suor se acumula no supercílio e nos ombros. A película
		// continua visível quando a gota cai abaixo de um pixel.
		vec3 film = p*vec3(24.,20.,24.) + vec3(0.,sin(6.283*wet.y)*.32,0.);
		float speck = grain(floor(film));
		vec3 bead = fract(film)-.5;
		float blur = smoothstep(.014,.042,pixel);
		float patch_wet = (.8+.36*speck+.123*noise);
		humidity *= mix(patch_wet,1.,blur);
		drop = smoothstep(.63,.91,speck)*(1.-smoothstep(.011,.156,dot(bead,bead)))*humidity*(1.-blur);
		// Poros e variação de cor fina saem ao afastar a câmera.
		float freckle = grain(floor(p*58.));
		base *= 1. + skin*((pore*.078+.066*(freckle-.5))*close_up+.184*(noise-.98));
	}
	base = mix(base,vec3(1.,.882,.8),.084*max(0.,pressure_wave)*skin);
	// Lesões e tatuagens entram antes da separação em planos, para
	// conservar o mesmo tom de luz da parte móvel que recebeu a marca.
	float face = smoothstep(-.48,-.29,scalp)*flesh;
	// Dois pequenos acentos acompanham o volume da face no espaço
	// de repouso, por baixo da sobrancelha e da mandíbula.
	float cheek_plane = smoothstep(.041,.253,p.x)*face;
	float ridge = 1.-smoothstep(.018,.047,abs(scalp-features.x-.061));
	float eye_field = 1.-smoothstep(.084,.141,abs(abs(p.z)-.143));
	base *= 1.-.144*ridge*eye_field*cheek_plane;
	float neck = (1.-smoothstep(.144,.24,abs(scalp+.473))) * smoothstep(-.085,.212,p.x)*flesh;
	base *= 1.-.126*neck;
	base *= mix(vec3(1.),vec3(1.,.66,.61),pose.z);
	vec3 paint = sports_ink(base,NORMAL,VIEW,flesh,hair,0.,humidity,face);
	if (studio && (flesh>.0 || hair>.0)) {
		// Dois painéis difusos de fotografia, sem os degraus de luz
		// da arena. As marcas acompanham o rosto ao girar a câmera.
		vec3 key_dir = vec3(-.516,.655,.547);
		float key = clamp(dot(NORMAL,key_dir)*.674+.433,.0,1.);
		float side = max(.0,dot(NORMAL,vec3(.746,.493,.447)));
		float glint = max(.0,dot(NORMAL,normalize(VIEW+key_dir)));
		float edge = 1.-abs(dot(NORMAL,VIEW));
		float dark = 1.-smoothstep(.211,.644,dot(base,vec3(.23,.66,.11)));
		vec3 key_light = mix(vec3(.44,.403,.469),vec3(1.091,1.052,1.018),key);
		vec3 photo = base*key_light + vec3(.036,.039,.061)*(.67+.52*dark);
		photo += base*vec3(.113,.134,.175)*side;
		photo += vec3(.156,.173,.204)*edge*edge*(.22+.78*side);
		photo += vec3(.153,.137,.121)*(.44*pow(glint,13.)+.37*pow(glint,39.));
		photo += vec3(.051,.011,.004)*(1.-abs(2.*key-1.));
		float texture_light = smoothstep(.031,.208,base.r-base.b);
		float texture_k = (.51+.49*close_up)*texture_light;
		float pores = grain(floor(p*374.))-.5;
		photo += (.302*relief+.026*(noise-.98)+.036*pores+.014*(grain_v-.5))*texture_k;
		photo *= 1.-.19*neck;
		if (scalp<-.46 && UV.y<.95) {
			// Recorte da pesagem. Costela, depressão axilar e laterais
			// do braço escurecem, mantendo a parte alta exposta à luz.
			float under = spot(vec2(abs(p.z)-.604,p.y-1.875),vec2(.154,.372));
			float glancing = smoothstep(.37,.986,dot(NORMAL,vec3(.683,.723,.092)));
			float down = smoothstep(.079,.76,-NORMAL.y);
			photo *= 1.-.216*under-.134*down-.106*edge;
			photo += vec3(.092,.074,.064)*glancing*glancing*texture_light;
		}
		if (scalp>-.55 && p.x>.035) {
			vec2 q = vec2(abs(p.z)/features.y,scalp);
			vec2 orbit = q-vec2(.161,features.x);
			float mask = smoothstep(.035,.216,p.x);
			float socket = spot(orbit-vec2(.0,.015),vec2(.119,.081));
			float lid = spot(orbit+vec2(.0,.042),vec2(.106,.027));
			float under = spot(orbit+vec2(.004,.067),vec2(.103,.012));
			float brow = spot(orbit-vec2(.012,.089),vec2(.172,.071));
			float malar = spot(orbit-vec2(.077,-.103),vec2(.124,.082));
			float hollow = spot(orbit-vec2(.123,-.229),vec2(.101,.089));
			float bridge = spot(q-vec2(.0,features.z+.096),vec2(.032,.147));
			float ala = spot(q-vec2(.081,features.z+.005),vec2(.034,.055));
			float nostril = spot(q-vec2(.053,features.z-.031),vec2(.022,.011));
			float lip = spot(q-vec2(.0,features.w-.067),vec2(.094,.026));
			float jawline = smoothstep(.242,.478,-scalp)*smoothstep(.09,.272,q.x);
			float shade = .256*socket+.107*under+.114*hollow+.432*nostril+.147*lip+.114*jawline;
			photo *= 1.-mask*shade;
			photo += mask*(vec3(.061,.039,.028)*(brow+lid+.87*ala)
				+vec3(.072,.053,.042)*malar+vec3(.061,.05,.049)*bridge);
		}
		if (hair>.0) {
			float lock = p.z*3.87+p.x*2.74+scalp*.6;
			vec3 fibre = vec3(p.x+.34*scalp,scalp,p.z-.25*scalp);
			float root = grain(floor(fibre*vec3(309.,104.,331.)));
			float filament = sin(83.*lock+3.7*sin(17.*lock+19.*scalp)+6.*root);
			vec3 dye = base*(.589+.235*key+.094*filament*close_up);
			dye += vec3(.066,.071,.095)*(.19+.28*glint+.325*edge);
			paint = mix(paint,dye,hair);
		}
		paint = mix(paint,photo,flesh);
	}
	if (!studio) {
		// Reflexo amplo do teto, de largura maior que o ponto de suor.
		// O rebote da lona ilumina o lado oposto ao refletor principal.
		float facing = max(.0,dot(NORMAL,VIEW));
		float roof = max(.0,dot(NORMAL,vec3(.412,.712,.568)));
		float glow = roof*roof;
		glow *= glow;
		float hue = smoothstep(.066,.25,base.r-base.b);
		float soft = smoothstep(-.51,.94,NORMAL.y);
		float skin_tone = dot(base,vec3(.215,.68,.105));
		float melanin = 1.-smoothstep(.22,.596,skin_tone);
		float scatter = flesh * (.56+.44*hue);
		// As superfícies grandes recebem uma transição difusa de cor,
		// com recorte frio só na parte externa, sem clarear as axilas.
		vec3 key = vec3(.914,.968,1.)*glow*glow*(.09+.08*humidity);
		vec3 fill = vec3(.042,.026,.028)*(1.-soft)*facing;
		vec3 body = paint*vec3(.951,.961,.981) + fill + key;
		body += vec3(.071,.079,.085) * melanin * (soft + .55*face);
		body -= vec3(.031,.016,.004)*melanin*(1.-.4*face);
		body += vec3(.063,.045,.072)*smoothstep(.57,.92,NORMAL.y);
		if (!spare && UV.y<.95) {
			float tissue = smoothstep(.56,.88,groove);
			float contrast = .089*(noise-.982) + .01*(grain_v-.5)*close_up;
			// Cor nas superfícies largas. Evita realçar o preto das
			// tatuagens e amortece o relevo quando o atleta se afasta.
			float texture_k = 1.-smoothstep(.028,.071,pixel);
			body += tissue*texture_k*(.61*relief+contrast);
			body *= .94+.092*smoothstep(.72,1.,groove);
			// Oclusão sob o braço, na inserção do deltoide e na virilha.
			float underarm = spot(vec2(abs(p.z)-.62,p.y-1.804),vec2(.161,.304));
			float adductor = (1.-smoothstep(.086,.336,abs(p.z)))*spot(vec2(0.,p.y+.63),vec2(1.,.816));
			body *= 1.-.26*underarm-.225*adductor;
		}
		paint = mix(paint,body,scatter);
		// O atlas lateral já absorve o reflexo entre mechas. Em volume,
		// compensa a segunda incidência de luz na calota e na barba.
		paint *= 1.-hair*(.132+.143*smoothstep(.084,.47,skin_tone));
		paint *= 1.-guard_shade*(.84+.16*face);
		if (face>.01) {
			// A maçã do rosto, o osso da sobrancelha e a borda inferior
			// da órbita têm tintas distintas, inclusive num perfil lateral.
			vec2 eye = vec2(abs(p.z)/features.y-.169,scalp-features.x);
			float socket = spot(eye,vec2(.129,.052));
			float cheek = spot(eye-vec2(.062,-.099),vec2(.138,.069));
			float brow = spot(eye-vec2(.031,.092),vec2(.18,.068));
			float arch = spot(eye-vec2(.092,-.205),vec2(.107,.092));
			vec3 planes = vec3(.073,.039,.025)*cheek + vec3(.079,.059,.04)*brow;
			paint += (planes - paint*(.19*socket+.127*arch))*cheek_plane;
		}
	}
	paint += vec3(.474,.511,.579)*drop*max(0.,dot(NORMAL,vec3(-.285,.64,.65)));
	paint += vec3(.09,.027,.012)*fresh;
	if (staff) {
		// Rebote levemente quente, como no traço da câmera lateral.
		// O uniforme continua escuro. A pele mantém o pigmento da ficha.
		vec3 cut = paint*mix(vec3(.69,.73,.82),vec3(.91,.92,.97),hair);
		vec3 complexion = paint*vec3(.876,.811,.766)+vec3(.021,.014,.012);
		paint = mix(cut,complexion,flesh);
	} else if (!studio) {
		// Curva de altas luzes antes do mapeamento de tons, preserva o
		// contraste em testas claras no instante do contato.
		vec3 excess = max(paint-vec3(.72),vec3(0.));
		paint -= flesh * (excess - excess/(1.+excess*1.8));
	}
	// A parcela direta mantém a sombra do adversário e da grade.
	ALBEDO = paint;
	EMISSION = paint*.917;
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR*ATTENUATION*(.139/PI)*max(dot(NORMAL,LIGHT),0.);
}
