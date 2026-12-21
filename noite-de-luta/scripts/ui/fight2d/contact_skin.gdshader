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
uniform bool fine_skin = false;
uniform float eye_dx = .154;
uniform float arm_axis = .737;
uniform float skin_phase = 0.;
uniform vec4 brow_style; // comprimento, arco, inclinação, espessura
uniform vec3 brow_trim; // distância e falhas em cada lado
uniform vec4 brow_ink : source_color;
uniform vec4 expression; // contração, impacto, abertura do maxilar, cansaço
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
	if (p.y<-.174 && p.y>-.546 && p.x>.04 && expression.x+expression.z>.01) {
		// Na expiração o queixo baixa e o masseter relaxa. A contração
		// reaparece com o maxilar travado na preparação do golpe.
		float z = abs(p.z)/features.y;
		float chin = spot(vec2(z,p.y+.464),vec2(.156,.088));
		float jaw = spot(vec2(z-.255,p.y+.265),vec2(.107,.142));
		VERTEX += NORMAL*size_ref.x*(.012*expression.x*jaw+.014*expression.z*chin);
	}
	if (p.x > .075 && abs(p.y)<.369 && (wet.w+face_marks.z+face_marks.w)>.001) {
		// A bolsa malar projeta-se abaixo do olho. O lábio e a asa
		// nasal podem inchar sem alterar a abertura da pálpebra.
		vec2 q = vec2(p.z*pose.x/features.y,p.y);
		vec2 eye = q-vec2(eye_dx,features.x);
		eye.y -= 1.21*eye.x*eye.x;
		float swelling = wet.w*(.038*spot(eye+vec2(-.02,.068),vec2(.129,.048))
			+.019*spot(eye-vec2(.029,.065),vec2(.127,.043)));
		swelling += .015*face_marks.z*spot(q-vec2(.024,features.z),vec2(.073,.065))
			+.014*face_marks.w*spot(q-vec2(.044,features.w),vec2(.104,.059));
		VERTEX += NORMAL*swelling*size_ref.x*smoothstep(.53,.91,COLOR.a);
	}
}

float grain(vec3 p) {
	vec3 q = fract(p * vec3(.1031,.1030,.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// Distância assinada ao filete, com diâmetro variável. O líquido
// estica no percurso e se acumula na extremidade por tensão superficial.
float trail(vec2 uv,vec2 line,float width) {
	float d = dot(line,line);
	if (d < .00002) return .2;
	float s = clamp(dot(uv,line)/d,0.,1.);
	vec2 p = uv-line*s;
	vec2 perp = vec2(line.y,-line.x)*inversesqrt(d);
	float offset = sin(uv.y*51.)*.0047 + sin(uv.y*22.-1.41)*.007;
	p -= perp*offset*s*(1.-s)*4.;
	float r = width*(.79-.48*s+.98*smoothstep(.948,1.,s)+.15*cos(uv.y*91.));
	return length(p)-r;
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
	float edge_light = 0.;
	float tissue_tint = 0.;
	float fluid_light = 0.;
	float sweat_zone = 1.;
	if (scalp > -.54) {
		vec2 q = vec2(p.z*pose.x/features.y,scalp);
		vec2 eye = q-vec2(eye_dx,features.x);
		float front = smoothstep(.025,.206,p.x);
		skin = (.63+.37*front)*(1.-smoothstep(.26,.392,scalp));
		sweat_zone = .83+.54*spot(vec2(0.,eye.y-.134),vec2(1.,.089));
		if (pose.w>.001 && front>.0) {
			// A órbita preserva uma faixa mais clara de pele tensionada.
			// A equimose concentra-se na meia-lua sob a pálpebra.
			eye.y += .0035*sin(q.x*64.+scalp*19.);
			eye.y -= 1.42*eye.x*eye.x;
			float orbital = spot(eye+vec2(-.013,.049),vec2(.142,.098));
			float lid = spot(eye+vec2(-.023,.047),vec2(.111,.027));
			float fold = spot(eye+vec2(-.018,.081),vec2(.122,.019));
			float brow = spot(eye-vec2(.027,.076),vec2(.122,.041));
			vec2 malar = q-vec2(eye_dx+.067,features.x-.114);
			malar.y -= .283*malar.x;
			float cheek = spot(malar,vec2(.148,.072));
			float nose = spot(q-vec2(.014,features.z+.028),vec2(.093,.107));
			float lip = spot(q-vec2(.073,features.w),vec2(.126,.069));
			bruise = front*((.73*orbital+.64*brow+.4*fold)*face_marks.x
				+(.33*orbital+.23*lid+.29*fold)*wet.w
				+cheek*face_marks.y+nose*face_marks.z+lip*face_marks.w);
			tissue_tint = front*(orbital*.61+fold*.39)*max(face_marks.x,wet.w);
			edge_light = wet.w*front*(.068*lid-.065*fold+.032*brow);
		}
		if (dot(sites,vec4(1.))>0. && front>0.) {
			for (int i=0; i<4; i++) {
				if (sites[i]<.001) continue;
				vec2 anchor = vec2(eye_dx+.062,features.x+.084);
				if (i==1) anchor = vec2(eye_dx+.081,features.x-.096);
				if (i==2) anchor = vec2(.039,features.z-.014);
				if (i==3) anchor = vec2(.077,features.w-.012);
				vec2 d = q-anchor;
				float size = smoothstep(0.,.36,sites[i]);
				float moist = smoothstep(0.,.36,flow[i]);
				float slope = i==0 ? -.21 : .41;
				vec2 wound = vec2(d.x,d.y-d.x*slope-.0024*sin(143.*d.x));
				bruise += .51*size*spot(wound,vec2(.089,.033));
				float crisp = clamp(pixel*.52,.0014,.012);
				float cut_rad = .003+.0038*size;
				float incision = length(wound*vec2(.124,1.));
				float cut = (1.-smoothstep(.31*cut_rad,cut_rad+crisp,incision))*(.58+.42*size);
				float width = .0022+.0032*moist+.0018*size;
				vec2 move = vec2(-.32,.47);
				// A gravidade vem do quadro de replay. O arco desvia
				// o líquido para a têmpora, além da borda do olho.
				if (i==0) {
					float arc = smoothstep(0.,.068,-d.y);
					d.x -= arc*(.038+.49*(p.x-.335)-.024*smoothstep(.155,.319,-d.y));
				}
				if (i==1) d.x += .027*smoothstep(0.,.225,-d.y);
				if (i==2) d.x -= .011*smoothstep(0.,.14,-d.y);
				float channel = trail(d,trace[i].xy*move,width);
				float dried = trail(d,trace[i].zw*move,width*.86);
				float stream = 1.-smoothstep(-.001,crisp+.001,channel);
				float wash = 1.-smoothstep(-.002,.008+crisp,dried);
				float blood = max(cut,max(stream*(.36+.49*moist),wash*(.29+.17*grain_v)));
				stain = max(stain,blood*front);
				fresh = max(fresh,moist*front*max(.53*cut,stream));
				if (fine_skin) {
					vec2 tip = d-trace[i].xy*move;
					float gleam = spot(tip+vec2(.003,-.002),vec2(.002,.0033))*stream;
					float gleam_edge = 1.-smoothstep(.0,.0021+crisp*.51,abs(channel+.0016));
					float film = smoothstep(.32,.89,.61+.39*cos(d.y*96.+sin(d.x*138.)));
					fluid_light += moist*front*close_up*(.47*gleam+.097*gleam_edge*film+.051*stream*grain_v);
				}
			}
		}
	} else if (UV.y>=.76 && UV.y<.949) {
		float side = p.z*pose.y;
		vec2 axis = vec2(side-.506,p.y+.31*(p.x-.049));
		float thigh = spot(axis-vec2(0.,size_ref.z*.688),vec2(.281,.412));
		float calf = spot(axis-vec2(0.,mix(size_ref.z,size_ref.w,.397)),vec2(.202,.371));
		bruise = (thigh*body_marks.y+calf*body_marks.z)*smoothstep(-.048,.127,p.x+.179);
	} else if (UV.y>=.54 && UV.y<.739) {
		bruise = body_marks.w*.78*spot(vec2(0.,p.y-.36+.19*p.x),vec2(1.,.398));
		if (wet.z>.006) {
			float outer = p.z*pose.x-arm_axis;
			float press = p.y-.39-.68*p.x+.019*sin(46.*p.x);
			float smear = spot(vec2(p.x-.059,press),vec2(.113,.053));
			smear += .62*spot(vec2(p.x,press+.102),vec2(.076,.024));
			float broken = .46+.56*grain_v+.166*cos(203.*press);
			stain = smoothstep(.138,.97,smear*broken)*smoothstep(.008,.24,wet.z)
				*smoothstep(-.08,.113,outer)*.67;
		}
	} else if (UV.y<.53) {
		float x = p.z*pose.x;
		bruise = body_marks.x*spot(vec2(x-.38,p.y-1.12+.34*x),vec2(.43,.31))*smoothstep(-.21,.19,p.x);
		sweat_zone += .26*smoothstep(1.19,1.71,p.y);
		if (wet.z>.006) {
			float drag = p.y-1.71-.37*x+.013*sin(x*33.);
			float smear = spot(vec2(x+.29,drag),vec2(.293,.086));
			smear += .6*spot(vec2(x+.27,drag+.124),vec2(.184,.039));
			smear += .81*spot(vec2(x-.39,p.y-1.84+.49*x),vec2(.17,.085));
			float broken = (.68+.53*grain_v+.21*sin(181.*drag));
			stain = smoothstep(.19,.84,smear*broken)*smoothstep(.048,.269,p.x)*smoothstep(.006,.211,wet.z)*.79;
			fresh = .53*stain;
		}
	} else {
		skin = 0.;
	}
	skin *= flesh;
	stain *= flesh;
	fresh *= flesh;
	// O modo reduzido controla a opacidade final da equimose. Usá-lo
	// dentro da curva de cor faria marcas sumirem em peles mais escuras.
	float region = 1./max(.3,pose.w);
	float pressure = clamp(bruise*region*(.827+1.56*(noise-.95)),0.,1.)*flesh;
	vec3 flush = base*vec3(1.,.428,.391)+vec3(.037,.005,.012);
	vec3 plum = base*vec3(.353,.179,.315)+vec3(.046,.006,.042);
	base = mix(base,mix(flush,plum,smoothstep(.21,.875,pressure+.26*tissue_tint*region)),.88*pose.w*smoothstep(0.,.792,pressure));
	// Cada gota tem fase e tamanho próprios. A película continua
	// visível a distância, quando a gota ocupa menos de um pixel.
	float humidity = clamp(wet.x*skin*(.56+.44*smoothstep(-1.3,1.63,p.y))*sweat_zone,0.,1.)*(1.-stain);
	float drop = 0.;
	if (!studio && !spare && skin>.0) {
		float freckle = grain(floor(p*58.));
		base *= 1.+skin*(((grain_v-.5)*.078+.066*(freckle-.5))*close_up+.184*(noise-.98));
		if (humidity>.063 && close_up>.0) {
			vec2 uv = vec2(p.z-.738*p.x,p.y)*vec2(16.9,11.34);
			uv.x += .27*sin(27.*p.y+5.*p.z);
			vec2 cell = floor(uv);
			float seed = grain(vec3(cell,72.+skin_phase));
			float clock = fract(wet.y+grain(vec3(cell,23.31+skin_phase)));
			float state = smoothstep(.0,.17,clock)*(1.-smoothstep(.81,1.,clock));
			vec2 center = vec2(.179+.635*grain(vec3(cell,17.)),.71-.459*clock*clock);
			vec2 bead = (fract(uv)-center)*vec2(.67,.86);
			float radius = .034+.046*seed;
			float aa_bead = clamp(pixel*5.6,.008,.093);
			float lens = 1.-smoothstep(.29*radius,radius+aa_bead,length(bead));
			float shine = 1.-smoothstep(0.,radius*.56+aa_bead,length(bead+vec2(.013,-.021)));
			float density = smoothstep(.93-.69*humidity,.911+.089*humidity,seed)*state*close_up;
			drop = density*humidity*(.46*shine-.092*lens);
			if (fine_skin) {
				float run = 1.-smoothstep(.0,.014+aa_bead,abs(bead.x));
				run *= smoothstep(.019,.067,bead.y)*(1.-smoothstep(.061,.069+.275*clock,bead.y));
				drop += .082*run*density*humidity;
				if (scalp>-.29 && p.x>.056 && humidity>.21) {
					// Filetes junto à têmpora, com menisco em contraluz.
					float lane = p.z*pose.x/features.y-.27-.58*(p.x-.29);
					float side = step(.067,lane);
					float t = fract(wet.y+skin_phase+side*.47);
					float rise = (.307-.127*side)-.357*t*t;
					vec2 drip = vec2(lane-.158*side+.007*cos(scalp*33.),scalp-rise);
					float amount = smoothstep(.01,.18,t)*(1.-smoothstep(.815,1.,t));
					float lens_rim = spot(drip,vec2(.0056,.0102));
					float light = spot(drip-vec2(.001,.004),vec2(.0036,.0045));
					float ridge = spot(vec2(drip.x,drip.y-.046),vec2(.0024,.049));
					drop += (light*.57-lens_rim*.134+.127*ridge)*amount*close_up*humidity;
				}
			}
		}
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
			if (!staff && close_up>.0 && cheek_plane>.0) {
				vec2 q = vec2(abs(p.z)/features.y,scalp);
				float jaw = q.y-features.w;
				float nose = q.y-features.z;
				float channel = spot(vec2(q.x-.019,jaw-.054),vec2(.011,.029));
				float ala = spot(vec2(q.x-.066,nose+.006),vec2(.035,.031));
				float chin = spot(vec2(q.x,jaw+.093),vec2(.096,.061));
				float under = spot(vec2(q.x,jaw+.048+.027*expression.z),vec2(.098,.016));
				float nostril = spot(vec2(q.x-.053,nose+.032),vec2(.041,.016));
				float zygoma = spot(eye-vec2(.109,-.069),vec2(.096,.032));
				float cheekbone = spot(eye-vec2(.089,-.177),vec2(.122,.059));
				float tension = .73*expression.x+.46*expression.y+.19*expression.w;
				float nasal_fold = .088-.49*(nose+.019);
				float smile = spot(vec2(q.x-nasal_fold,jaw-.037),vec2(.019,.078));
				float fold = spot(vec2(q.x-.03-.128*eye.y,eye.y-.079),vec2(.013,.05));
				float shade = .184*under+.317*nostril+.127*cheekbone+.043*socket;
				shade += (.081+.135*tension)*smile+.136*tension*fold;
				vec3 accents = vec3(.069,.058,.051)*(.86*ala+.58*channel+.72*chin+.81*zygoma);
				paint += (accents-shade*paint)*close_up*cheek_plane;
			}
		}
	}
	// O arco segue a superfície. A raiz desce e se aproxima do nariz
	// sob esforço. No impacto a cauda preserva a altura e o lado
	// atingido responde ao inchaço. Mesmo traço em ambos os perfis.
	if (!studio && p.x>.14 && abs(scalp-features.x-.056)<.081 && flesh>.0) {
		float tense = min(1.,expression.x+.56*expression.y);
		float swell = p.z*pose.x>.0 ? wet.w : .0;
		float half_span = max(.01,brow_style.x);
		float u = (abs(p.z)/features.y-eye_dx-.016+.008*tense)/half_span;
		float rise = brow_style.y*(1.-.63*u*u-.301*abs(u-.348));
		float height = .046+brow_trim.x+rise+.009*swell-.012*tense;
		height += (brow_style.z+.014*tense)*u-.018*smoothstep(.341,1.,u);
		float d = scalp-features.x-height;
		float span = brow_style.w*(1.-.271*u)*(1.-.966*pow(abs(u),4.));
		float fiber = sin(131.*u-263.*d+skin_phase)*cos(58.*u+67.*d);
		span *= 1.+.072*fiber*close_up;
		float aa_hair = clamp(.53*pixel,.0018,.018);
		float cut = p.z>.0 ? brow_trim.y : brow_trim.z;
		float split = cut*(1.-smoothstep(.031,.077+aa_hair*5.,abs(u-.5-2.71*d)));
		float opacity = 1.-smoothstep(-aa_hair,aa_hair,abs(d)-span);
		opacity *= smoothstep(.146,.229,p.x)*(1.-split)*(1.-smoothstep(.85,1.05,abs(u)));
		vec3 dye = brow_ink.rgb*.81+vec3(.021,.018,.015);
		dye += .071*max(.0,fiber)*close_up+.057*smoothstep(.001,.02,d);
		paint = mix(paint,dye,.986*opacity);
	}
	if (!studio && !staff) {
		paint += vec3(1.,.81,.83)*edge_light*flesh;
		float glint = max(0.,dot(NORMAL,vec3(-.309,.423,.85)));
		float flash = glint*glint;
		flash *= flash;
		float shine = max(0.,dot(NORMAL,vec3(.442,.321,.836)));
		float glaze = shine*shine;
		glaze *= glaze;
		glaze *= glaze;
		float sheen = humidity*(.041*flash+.109*flash*flash*flash+.084*glaze*glaze*face);
		paint *= 1.-humidity*.048;
		paint += vec3(.817,.897,1.)*(sheen+drop*(.59+.67*glint));
		vec3 fluid = mix(vec3(.185,.017,.033),vec3(.471,.016,.033),fresh);
		fluid *= .78+.19*glint+.09*grain_v;
		paint = mix(paint,fluid,clamp(stain*1.09,0.,1.));
		paint += fluid_light*flesh*vec3(1.,.71,.67);
	}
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
	// Luz de arena. Preserva a cor da ficha sob os refletores e usa a
	// normal deformada para o brilho da pele em movimento.
	float bounce = .917;
	if (!studio && !staff) {
		float above = clamp(dot(NORMAL, normalize(vec3(.23,.91,.33))),0.,1.);
		float clearcoat = pow(max(dot(NORMAL, normalize(VIEW+vec3(.23,.91,.33))),0.),32.);
		paint *= mix(vec3(1.),vec3(.94,.90,.89)+vec3(.094,.091,.082)*above,flesh);
		paint += vec3(.081,.077,.069)*clearcoat*flesh;
		bounce = .806;
	}
	ALBEDO = paint;
	EMISSION = paint*bounce;
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR*ATTENUATION*((studio || staff ? .139 : .296)/PI)*max(dot(NORMAL,LIGHT),0.);
}
