shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
#include "fight_ink.gdshaderinc"

// CUSTOM0 traz a posição antes da deformação pelo esqueleto. Uma marca
// permanece na mesma parte da pele quando o osso gira ou a câmera muda.
uniform sampler2D detail : source_color, filter_linear_mipmap;
uniform bool title = false;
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
uniform vec4 trace[4]; // deslocamentos de cada canal, fresco e seco
varying vec3 rest;
varying float pressure_wave;

float spot(vec2 q, vec2 radius) {
	vec2 xy = q / radius;
	return exp2(-1.67 * dot(xy, xy));
}

void vertex() {
	rest = CUSTOM0.xyz / size_ref.x;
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
	float aa = clamp(.46*fwidth(seam.y),.011,.286);
	vec4 map = texture(detail,vec2(UV.x,min(UV.y,.98)));
	vec3 base = map.rgb*COLOR.rgb;
	if (UV.y>1.5) {
		base = COLOR.rgb;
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
	float hair = 1.-smoothstep(.24,.52,COLOR.a);
	float flesh = smoothstep(.716,.935,COLOR.a);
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
	float humidity = wet.x*skin;
	vec3 film = p*31.+vec3(0.,sin(6.283*wet.y)*.25,0.);
	float speck = grain(floor(film));
	vec3 bead = fract(film)-.5;
	float drop = smoothstep(.71,.93,speck)*(1.-smoothstep(.017,.164,dot(bead,bead)))*humidity;
	base *= 1. + skin*(grain_v-.5)*.031;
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
	// Linhas oblíquas ancoradas à malha. A frequência sai antes
	// de tocar o limite da amostragem, evitando cintilação em movimento.
	if (studio) {
		float field = dot(rest,vec3(-18.7,31.5,16.87));
		float near = 1.-smoothstep(.136,.46,fwidth(field));
		float line = 1.-smoothstep(.025,.165,abs(fract(field)-.5));
		float dark = 1.-smoothstep(-.42,-.046,dot(NORMAL,vec3(-.416,.765,.492)));
		paint *= 1.-line*dark*near*.185;
	}
	paint += vec3(.209,.24,.278)*drop*max(0.,dot(NORMAL,vec3(-.285,.64,.65)));
	paint += vec3(.09,.027,.012)*fresh;
	if (staff) {
		paint = mix(paint,vec3(dot(paint,vec3(.25,.65,.1))),.27)*vec3(.846,.867,.913);
	}
	// A parcela direta mantém a sombra do adversário e da grade.
	ALBEDO = paint;
	EMISSION = paint*.917;
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR*ATTENUATION*(.139/PI)*max(dot(NORMAL,LIGHT),0.);
}
