shader_type canvas_item;
// A textura aqui contém só a arena. O placar é composto depois em
// resolução nativa. Os cinco pontos servem para a borda e para o detalhe.
uniform float vignette = .154;
uniform sampler2D palette : filter_linear, repeat_disable;
uniform float steps = 33.;
uniform vec3 shot = vec3(0.);
uniform float sharp = .30;
uniform float grade = 1.;
// 0: imagem limpa de jogo. 1: câmera de TV, com lente, sensor e cantos mais escuros.
uniform float air = 1.;
// Ajustes da pessoa (ViewTuning): brilho da luta e, no celular, a suavização leve das bordas.
uniform float bright = 1.;
uniform bool soft_edge = false;
uniform float crisp = 1.;
uniform vec2 own_tone = vec2(1.); // contraste e cor escolhidos pela pessoa

vec3 toned_by_hand(vec3 c) {
	c = mix(vec3(dot(c,vec3(.2126,.7152,.0722))),c,own_tone.y);
	// O meio fica em .36, o tom da pele na luz: mudar o contraste não escurece a luta.
	return clamp((c-.36)*own_tone.x+.36,0.,1.);
}
// Filtro da Oficina (image_filter.gd). Com tudo em zero a conta é a de sempre.
uniform float own = 0.;
// Grão, cores separadas na borda, borda desfocada, vidro curvo.
uniform vec4 glass = vec4(0.);
// Linhas de TV, fita gasta e o formato da tela (largura por altura, 0 é a tela cheia).
uniform vec4 tube = vec4(0.);

float speck(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * .1031);
	q += dot(q,q.yzx + 33.33);
	return fract((q.x+q.y) * q.z);
}

float luma(vec3 c) {
	return dot(c,vec3(.2126,.7152,.0722));
}

// Trilinear em duas leituras bilineares. Centros de texel nos extremos
// de cada fatia impedem que a filtragem salte para outra cor.
vec3 film_color(vec3 c) {
	vec3 cell = clamp(c,0.,1.) * (steps - 1.);
	float z = min(steps - 2.,floor(cell.b));
	vec2 uv = (cell.rg + vec2(z*steps+.5,.5)) / vec2(steps*steps,steps);
	vec3 left = texture(palette,uv).rgb;
	vec3 right = texture(palette,uv+vec2(1./steps,0.)).rgb;
	return mix(left,right,cell.b-z);
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	// Barril de menos de 1% da objetiva de zoom. O quadro continua cheio até a borda.
	vec2 r = UV - .5;
	vec2 at = .5 + r * (1. + .030 * air * (dot(r,r) - .5));
	float shown = 1.;
	if (own > 0.) {
		// O meio de cada lado continua na borda; só os cantos entram, e fora do vidro é preto.
		float bend = .62 * glass.w;
		at = .5 + (at - .5) * (1. + bend*dot(r,r)) / (1. + bend*.25);
		vec2 rim = smoothstep(vec2(.5),vec2(.5)-max(px*1.5,vec2(.004)*glass.w),abs(at-.5));
		shown = glass.w > 0. ? rim.x*rim.y : 1.;
		float band = speck(vec2(floor(at.y*72.),floor(TIME*11.)));
		at.x += tube.y * (.0011*sin(at.y*240.+TIME*13.) + .007*smoothstep(.965,1.,band)*(band-.5));
	}
	vec3 raw = texture(TEXTURE, at).rgb;
	vec3 n = texture(TEXTURE,at-vec2(0.,px.y)).rgb;
	vec3 s = texture(TEXTURE,at+vec2(0.,px.y)).rgb;
	vec3 e = texture(TEXTURE,at+vec2(px.x,0.)).rgb;
	vec3 w = texture(TEXTURE,at-vec2(px.x,0.)).rgb;
	vec3 mean = (n+s+e+w)*.25;
	float y = luma(raw);
	float low = min(min(luma(n),luma(s)),min(luma(e),luma(w)));
	float high = max(max(luma(n),luma(s)),max(luma(e),luma(w)));
	float edge = smoothstep(.09,.42,high-low);
	if (soft_edge && high-low > max(.045,high*.14)) {
		// Um degrau de contorno: andar ao longo dele, e não através, apaga a escada sem borrar a textura da pele.
		float nw = luma(texture(TEXTURE,at-px).rgb);
		float se = luma(texture(TEXTURE,at+px).rgb);
		float ne = luma(texture(TEXTURE,at+vec2(px.x,-px.y)).rgb);
		float sw = luma(texture(TEXTURE,at+vec2(-px.x,px.y)).rgb);
		vec2 along = vec2(sw+se-nw-ne, nw+sw-ne-se);
		float cramp = 1./(min(abs(along.x),abs(along.y)) + max((nw+ne+sw+se)*.031,.0078));
		along = clamp(along*cramp,vec2(-8.),vec2(8.)) * px;
		vec3 near = .5*(texture(TEXTURE,at-along*.1667).rgb + texture(TEXTURE,at+along*.1667).rgb);
		vec3 wide = .5*near + .25*(texture(TEXTURE,at-along*.5).rgb + texture(TEXTURE,at+along*.5).rgb);
		float got = luma(wide);
		raw = got < min(low,min(min(nw,ne),min(sw,se))) || got > max(high,max(max(nw,ne),max(sw,se))) ? near : wide;
		y = luma(raw);
	}
	// Evitar uma linha clara entre o personagem e as áreas escuras.
	// Suavizar em particular os pontos de alta frequência no alambrado.
	float alias = smoothstep(.08,.36,abs(y-luma(mean)));
	float weight = mix(sharp*1.15, -.12,edge);
	weight = min(weight,.34-.62*alias) * crisp;
	float most = .048 * max(crisp,1.);
	vec3 c = clamp(raw+clamp((raw-mean)*weight,vec3(-most),vec3(most)),0.,1.);
	if (own > 0.) {
		vec2 away = r*dot(r,r)*glass.y*.052 + vec2(tube.y*.0032,0.);
		if (glass.y + tube.y > 0.) {
			c.r = texture(TEXTURE,at+away).r;
			c.b = texture(TEXTURE,at-away).b;
		}
		float haze = glass.z * smoothstep(.16,.62,length(r*vec2(.92,1.05)));
		if (haze > .01) {
			vec2 wide = px * (1. + 5.5*haze) * max(1.,.0014/px.y);
			vec3 soft = texture(TEXTURE,at+wide*vec2(.9,.4)).rgb + texture(TEXTURE,at+wide*vec2(-.4,.9)).rgb
				+ texture(TEXTURE,at+wide*vec2(-.9,-.4)).rgb + texture(TEXTURE,at+wide*vec2(.4,-.9)).rgb
				+ texture(TEXTURE,at+wide*vec2(1.7,-1.1)).rgb + texture(TEXTURE,at+wide*vec2(1.1,1.7)).rgb
				+ texture(TEXTURE,at+wide*vec2(-1.7,1.1)).rgb + texture(TEXTURE,at+wide*vec2(-1.1,-1.7)).rgb;
			c = mix(c,(c+soft)/9.,min(1.,haze*1.6));
		}
	}
	// Ajuste por plano antes do acabamento da transmissão. O centro
	// do ringue já recebe mais luz quando a câmera sobe.
	float v = luma(c);
	float dark = 1. - smoothstep(.09,.56,v);
	vec3 toned = film_color(c);
	float lift = shot.x * .26 * dark * v;
	lift += shot.y * (.40-v) * v * (1.-v) * .14;
	lift += shot.z * (v-.36) * v * (1.-v) * .25;
	toned += vec3(lift);
	// O modo limpo prioriza o gesto e preserva o branco de referência.
	c = mix(c,toned,max(own,grade*mix(.52,1.,air)));
	vec2 q = (UV - .5) * vec2(1.,.9);
	float falloff = smoothstep(.31,.745,length(q));
	c = max(c,vec3(.0)) * (1. - vignette * mix(.35,1.,max(air,own)) * falloff);
	if (own > 0.) {
		float rows = min(262.,.34/px.y);
		c *= 1. + tube.x * (.10 - .46 * (.5+.5*cos(at.y*rows*6.28318)));
		// O grão pesa no meio-tom e some no branco, como na película.
		float noise = speck(floor(UV/px*.8) + fract(floor(TIME*24.)*vec2(.754,.569))*719.) - .5;
		float tone = luma(c);
		c += noise * (glass.x*.21 + tube.y*.05) * (1.-.62*tone) * smoothstep(-.06,.16,tone);
		c *= shown;
		if (tube.z > 0.) {
			// Na tela em pé a faixa não pode comer a luta: sobra pelo menos isto do quadro.
			float ratio = px.y/px.x / tube.z;
			vec2 gate = ratio < 1. ? vec2(1.,max(ratio,.66)) : vec2(1./ratio,1.);
			vec2 cut = step(abs(UV-.5)*2.,gate);
			c *= cut.x*cut.y;
		}
	}
	// Preto de transmissão: nos quadros de referência o escuro da casa fica entre 10 e 16 de 255, nunca em zero. Os filtros
	// da Oficina cuidam do próprio preto.
	c = mix(c, vec3(.037,.036,.037) + c * .963, grade * (1. - own));
	c = toned_by_hand(c);
	// O preto fica preto e o branco não passa do branco: só o meio do tom sobe ou desce.
	COLOR = vec4(1. - pow(1. - clamp(c,vec3(0.),vec3(1.)),vec3(bright)),1.);
}
